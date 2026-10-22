const prisma = require('../config/prisma');
const { ApiError } = require('../utils/response.util');

const PAYMENT_WINDOW_MS = 24 * 60 * 60 * 1000;

function toNumberOrNull(value) {
  if (value === null || value === undefined) return null;
  return Number(value);
}

function effectiveStartingPrice(auction) {
  return toNumberOrNull(auction.startingPriceIdr) ?? toNumberOrNull(auction.proposedStartPrice);
}

function minimumNextBid(auction) {
  const starting = effectiveStartingPrice(auction);
  const increment = toNumberOrNull(auction.bidIncrementIdr) ?? 0;
  const current = toNumberOrNull(auction.currentBidIdr);
  return current !== null ? current + increment : starting;
}

function formatBid(bid) {
  return {
    id: bid.id,
    auctionId: bid.auctionId,
    bidderId: bid.bidderId,
    amountIdr: Number(bid.amountIdr),
    isWinning: bid.isWinning,
    createdAt: bid.createdAt,
    bidder: bid.bidder || undefined,
  };
}

function formatProduct(product) {
  if (!product) return null;
  return {
    id: product.id,
    sellerId: product.sellerId,
    title: product.title,
    description: product.description,
    category: product.category,
    size: product.size,
    conditionRating: product.conditionRating,
    priceIdr: Number(product.priceIdr),
    imageUrl: product.imageUrl,
    imageUrls: product.imageUrls && product.imageUrls.length > 0 ? product.imageUrls : [product.imageUrl],
    styleTags: product.styleTags,
    status: product.status,
    seller: product.seller || undefined,
  };
}

function formatAuction(auction, { bids, bidCount } = {}) {
  if (!auction) return null;
  return {
    id: auction.id,
    productId: auction.productId,
    requestedById: auction.requestedById,
    proposedStartPrice: Number(auction.proposedStartPrice),
    startingPriceIdr: toNumberOrNull(auction.startingPriceIdr),
    bidIncrementIdr: toNumberOrNull(auction.bidIncrementIdr),
    startsAtUtc: auction.startsAtUtc,
    endsAtUtc: auction.endsAtUtc,
    status: auction.status,
    currentBidIdr: toNumberOrNull(auction.currentBidIdr),
    currentBidderId: auction.currentBidderId,
    winnerId: auction.winnerId,
    winningBidIdr: toNumberOrNull(auction.winningBidIdr),
    paymentDeadlineUtc: auction.paymentDeadlineUtc,
    reviewNote: auction.reviewNote,
    finalizedAt: auction.finalizedAt,
    createdAt: auction.createdAt,
    effectiveStartingPrice: effectiveStartingPrice(auction),
    minimumNextBid: minimumNextBid(auction),
    bidCount: bidCount !== undefined ? bidCount : (auction._count?.bids ?? undefined),
    product: formatProduct(auction.product),
    bids: bids ? bids.map(formatBid) : undefined,
  };
}

async function lockAuction(tx, auctionId) {
  const rows = await tx.$queryRaw`
    SELECT id FROM auctions WHERE id = ${auctionId}::uuid FOR UPDATE
  `;
  if (!rows || rows.length === 0) return null;
  return tx.auction.findUnique({ where: { id: auctionId } });
}

async function finalizeAuction(tx, auction, now) {
  const topBid = await tx.auctionBid.findFirst({
    where: { auctionId: auction.id },
    orderBy: [{ amountIdr: 'desc' }, { createdAt: 'asc' }],
  });

  if (!topBid) {
    return tx.auction.update({
      where: { id: auction.id },
      data: { status: 'EXPIRED', finalizedAt: now },
    });
  }

  await tx.auctionBid.updateMany({
    where: { auctionId: auction.id, isWinning: true },
    data: { isWinning: false },
  });

  await tx.auctionBid.update({
    where: { id: topBid.id },
    data: { isWinning: true },
  });

  await tx.product.update({
    where: { id: auction.productId },
    data: {
      status: 'IN_ESCROW',
      priceIdr: topBid.amountIdr,
    },
  });

  return tx.auction.update({
    where: { id: auction.id },
    data: {
      status: 'PENDING_PAYMENT',
      currentBidIdr: topBid.amountIdr,
      currentBidderId: topBid.bidderId,
      winnerId: topBid.bidderId,
      winningBidIdr: topBid.amountIdr,
      paymentDeadlineUtc: new Date(now.getTime() + PAYMENT_WINDOW_MS),
      finalizedAt: now,
    },
  });
}

async function applyTimeState(tx, auction, now = new Date()) {
  if (!auction) return null;

  const endsAt = auction.endsAtUtc ? new Date(auction.endsAtUtc) : null;
  const startsAt = auction.startsAtUtc ? new Date(auction.startsAtUtc) : null;

  if ((auction.status === 'SCHEDULED' || auction.status === 'ACTIVE') && endsAt && now >= endsAt) {
    return finalizeAuction(tx, auction, now);
  }

  if (auction.status === 'SCHEDULED' && startsAt && now >= startsAt) {
    return tx.auction.update({
      where: { id: auction.id },
      data: { status: 'ACTIVE' },
    });
  }

  if (auction.status === 'PENDING_PAYMENT' && auction.paymentDeadlineUtc && now >= new Date(auction.paymentDeadlineUtc)) {
    await tx.product.updateMany({
      where: { id: auction.productId, status: 'IN_ESCROW' },
      data: { status: 'AVAILABLE' },
    });

    return tx.auction.update({
      where: { id: auction.id },
      data: { status: 'EXPIRED', finalizedAt: now },
    });
  }

  return auction;
}

/**
 * Finalizes ended auctions and activates scheduled ones. Safe to call on every read.
 */
async function syncAuctionStates() {
  const now = new Date();

  await prisma.auction.updateMany({
    where: {
      status: 'SCHEDULED',
      startsAtUtc: { lte: now },
      endsAtUtc: { gt: now },
    },
    data: { status: 'ACTIVE' },
  });

  const due = await prisma.auction.findMany({
    where: {
      OR: [
        { status: { in: ['SCHEDULED', 'ACTIVE'] }, endsAtUtc: { lte: now } },
        { status: 'PENDING_PAYMENT', paymentDeadlineUtc: { lte: now } },
      ],
    },
    select: { id: true },
  });

  for (const item of due) {
    await prisma.$transaction(async (tx) => {
      const locked = await lockAuction(tx, item.id);
      await applyTimeState(tx, locked, now);
    });
  }
}

async function getAuctionDetail(auctionId) {
  await syncAuctionStates();

  const auction = await prisma.auction.findUnique({
    where: { id: auctionId },
    include: {
      product: {
        include: {
          seller: {
            select: {
              id: true,
              username: true,
              fullName: true,
              avatarUrl: true,
              isKycVerified: true,
            },
          },
        },
      },
      bids: {
        orderBy: [{ amountIdr: 'desc' }, { createdAt: 'asc' }],
        take: 30,
        include: {
          bidder: {
            select: { id: true, username: true, fullName: true, avatarUrl: true },
          },
        },
      },
      _count: { select: { bids: true } },
    },
  });

  if (!auction) return null;
  return formatAuction(auction, { bids: auction.bids, bidCount: auction._count.bids });
}

async function placeBid({ auctionId, bidderId, amountIdr }) {
  const amount = Number(amountIdr);
  const now = new Date();

  return prisma.$transaction(async (tx) => {
    let auction = await lockAuction(tx, auctionId);
    if (!auction) {
      throw new ApiError(404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    auction = await applyTimeState(tx, auction, now);

    if (auction.status !== 'ACTIVE') {
      const message = auction.status === 'PENDING'
        ? 'Lelang belum disetujui admin.'
        : auction.status === 'SCHEDULED'
          ? 'Lelang belum dibuka.'
          : 'Lelang sudah ditutup.';
      throw new ApiError(409, 'AUCTION_NOT_ACTIVE', message);
    }

    if (!auction.startsAtUtc || !auction.endsAtUtc || now < new Date(auction.startsAtUtc) || now >= new Date(auction.endsAtUtc)) {
      throw new ApiError(409, 'AUCTION_NOT_ACTIVE', 'Lelang sedang tidak menerima tawaran.');
    }

    const product = await tx.product.findUnique({ where: { id: auction.productId } });
    if (!product) {
      throw new ApiError(404, 'PRODUCT_NOT_FOUND', 'Produk lelang tidak ditemukan.');
    }

    if (product.sellerId === bidderId) {
      throw new ApiError(403, 'CANNOT_BID_OWN_AUCTION', 'Penjual tidak boleh menawar produk lelangnya sendiri.');
    }

    if (product.status !== 'AVAILABLE') {
      throw new ApiError(409, 'AUCTION_PRODUCT_UNAVAILABLE', 'Produk lelang sudah tidak tersedia.');
    }

    if (!Number.isFinite(amount) || amount <= 0) {
      throw new ApiError(400, 'VALIDATION_ERROR', 'Nominal tawaran tidak valid.');
    }

    const minimum = minimumNextBid(auction);
    if (amount < minimum) {
      throw new ApiError(
        400,
        'BID_TOO_LOW',
        `Tawaran minimal ${new Intl.NumberFormat('id-ID', { style: 'currency', currency: 'IDR', maximumFractionDigits: 0 }).format(minimum)}.`
      );
    }

    const bidder = await tx.user.findUnique({ where: { id: bidderId } });
    if (!bidder) {
      throw new ApiError(404, 'USER_NOT_FOUND', 'Akun penawar tidak ditemukan.');
    }

    if (Number(bidder.walletBalance) < amount) {
      throw new ApiError(400, 'INSUFFICIENT_BALANCE', 'Saldo Hearts Pay tidak mencukupi untuk nominal tawaran ini.');
    }

    await tx.auctionBid.updateMany({
      where: { auctionId: auction.id, isWinning: true },
      data: { isWinning: false },
    });

    const bid = await tx.auctionBid.create({
      data: {
        auctionId: auction.id,
        bidderId,
        amountIdr: amount,
        isWinning: true,
      },
    });

    const updatedAuction = await tx.auction.update({
      where: { id: auction.id },
      data: {
        currentBidIdr: amount,
        currentBidderId: bidderId,
        status: 'ACTIVE',
      },
    });

    return {
      auction: formatAuction(updatedAuction),
      bid: formatBid(bid),
      minimumNextBid: minimumNextBid(updatedAuction),
    };
  });
}

async function checkoutAuction({ auctionId, buyerId, shippingAddressId, courierName, shippingCostIdr, currencyUsed }) {
  const now = new Date();

  return prisma.$transaction(async (tx) => {
    let auction = await lockAuction(tx, auctionId);
    if (!auction) {
      throw new ApiError(404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    auction = await applyTimeState(tx, auction, now);

    if (auction.status !== 'PENDING_PAYMENT') {
      throw new ApiError(409, 'AUCTION_NOT_PAYABLE', 'Lelang ini belum selesai atau sudah dibayar.');
    }

    if (!auction.winnerId || auction.winnerId !== buyerId) {
      throw new ApiError(403, 'NOT_AUCTION_WINNER', 'Hanya pemenang lelang yang dapat melakukan pembayaran.');
    }

    if (auction.paymentDeadlineUtc && now >= new Date(auction.paymentDeadlineUtc)) {
      throw new ApiError(409, 'PAYMENT_EXPIRED', 'Batas waktu pembayaran lelang sudah habis.');
    }

    if (!auction.winningBidIdr) {
      throw new ApiError(409, 'AUCTION_NOT_PAYABLE', 'Nominal pemenang lelang tidak tersedia.');
    }

    const product = await tx.product.findUnique({ where: { id: auction.productId } });
    if (!product) {
      throw new ApiError(404, 'PRODUCT_NOT_FOUND', 'Produk lelang tidak ditemukan.');
    }

    if (product.sellerId === buyerId) {
      throw new ApiError(403, 'CANNOT_BUY_OWN_PRODUCT', 'Penjual tidak dapat membeli produknya sendiri.');
    }

    const amountIdr = Number(auction.winningBidIdr);
    const shippingCost = Number(shippingCostIdr || 0);
    const netPaidIdr = amountIdr + shippingCost;

    const buyer = await tx.user.findUnique({ where: { id: buyerId } });
    if (!buyer) {
      throw new ApiError(404, 'USER_NOT_FOUND', 'Akun pembeli tidak ditemukan.');
    }

    if (Number(buyer.walletBalance) < netPaidIdr) {
      throw new ApiError(400, 'INSUFFICIENT_BALANCE', 'Saldo Hearts Pay tidak mencukupi untuk pembayaran lelang ini.');
    }

    const newBalance = Number(buyer.walletBalance) - netPaidIdr;

    await tx.user.update({
      where: { id: buyerId },
      data: { walletBalance: newBalance },
    });

    const order = await tx.order.create({
      data: {
        productId: product.id,
        buyerId,
        sellerId: product.sellerId,
        shippingAddressId: shippingAddressId || null,
        courierName: courierName || 'Reguler Kurir',
        shippingCostIdr: shippingCost,
        amountIdr,
        discountIdr: 0,
        netPaidIdr,
        currencyUsed: currencyUsed || 'IDR',
        status: 'PAID_IN_ESCROW',
      },
    });

    const shippingLabel = shippingCost > 0 ? ` + Ongkir Rp${shippingCost.toLocaleString('id-ID')}` : ' (Gratis Ongkir)';
    await tx.walletTransaction.create({
      data: {
        userId: buyerId,
        orderId: order.id,
        type: 'ESCROW_HOLD',
        amountIdr: -netPaidIdr,
        balanceAfter: newBalance,
        description: `Escrow hold pemenang lelang #${order.id.slice(0, 8)}${shippingLabel}`,
      },
    });

    await tx.auction.update({
      where: { id: auction.id },
      data: { status: 'SETTLED', finalizedAt: now },
    });

    return {
      order: {
        id: order.id,
        status: order.status,
        amountIdr: Number(order.amountIdr),
        shippingCostIdr: Number(order.shippingCostIdr),
        netPaidIdr: Number(order.netPaidIdr),
        courierName: order.courierName,
      },
      walletBalance: newBalance,
    };
  });
}

async function forceCloseAuction(auctionId) {
  return prisma.$transaction(async (tx) => {
    const auction = await lockAuction(tx, auctionId);
    if (!auction) {
      throw new ApiError(404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    if (!['SCHEDULED', 'ACTIVE'].includes(auction.status)) {
      throw new ApiError(409, 'AUCTION_NOT_CLOSABLE', 'Hanya lelang terjadwal atau aktif yang dapat ditutup paksa.');
    }

    return finalizeAuction(tx, auction, new Date());
  });
}

async function cancelAuction(auctionId) {
  return prisma.$transaction(async (tx) => {
    const auction = await lockAuction(tx, auctionId);
    if (!auction) {
      throw new ApiError(404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    if (['SETTLED', 'CANCELLED'].includes(auction.status)) {
      throw new ApiError(409, 'AUCTION_NOT_CANCELLABLE', 'Lelang ini tidak dapat dibatalkan.');
    }

    await tx.product.updateMany({
      where: { id: auction.productId, status: 'IN_ESCROW' },
      data: { status: 'AVAILABLE' },
    });

    return tx.auction.update({
      where: { id: auction.id },
      data: { status: 'CANCELLED', finalizedAt: new Date() },
    });
  });
}

module.exports = {
  PAYMENT_WINDOW_MS,
  formatAuction,
  getAuctionDetail,
  placeBid,
  checkoutAuction,
  cancelAuction,
  forceCloseAuction,
  syncAuctionStates,
  effectiveStartingPrice,
  minimumNextBid,
};
