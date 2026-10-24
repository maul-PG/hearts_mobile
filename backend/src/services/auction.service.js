const prisma = require('../config/prisma');
const { ApiError } = require('../utils/response.util');
const { createNotification } = require('../utils/notification.util');

const configuredPaymentWindow = Number(process.env.AUCTION_PAYMENT_WINDOW_MS);
const PAYMENT_WINDOW_MS =
  Number.isFinite(configuredPaymentWindow) && configuredPaymentWindow > 0
    ? configuredPaymentWindow
    : 24 * 60 * 60 * 1000;
const ANTI_SNIPING_WINDOW_MS = 2 * 60 * 1000;
const ANTI_SNIPING_EXTENSION_MS = 2 * 60 * 1000;
const MAX_AUCTION_RESUBMITS = 3;
const BLOCKING_AUCTION_STATUSES = ['PENDING', 'SCHEDULED', 'ACTIVE', 'PENDING_PAYMENT'];

function toNumberOrNull(value) {
  if (value === null || value === undefined) return null;
  return Number(value);
}

function auctionShortId(id) {
  return String(id || '').slice(0, 8);
}

async function assertProductNotAuctionLocked(
  db,
  productId,
  message = 'Produk ini sedang terikat sesi lelang dan tidak dapat dibeli atau ditawar lewat jalur biasa.'
) {
  const auction = await db.auction.findUnique({
    where: { productId },
    select: { status: true },
  });

  if (auction && BLOCKING_AUCTION_STATUSES.includes(auction.status)) {
    throw new ApiError(409, 'AUCTION_LOCKED', message);
  }
}

function canResubmitAuction(auction) {
  if (!auction?.product) return false;
  if (!auction.product.isRare || auction.product.status !== 'AVAILABLE') return false;
  if ((auction.resubmitCount || 0) >= MAX_AUCTION_RESUBMITS) return false;
  if (auction.status === 'EXPIRED') return true;
  if (auction.status === 'CANCELLED') {
    return auction.rejectionCode == null || auction.rejectionCode === 'PRICE_NOT_SUITABLE';
  }
  return false;
}

async function adjustWalletBalance(
  tx,
  { userId, delta, type, auctionId = null, orderId = null, description, insufficientMessage }
) {
  const user = await tx.user.findUnique({ where: { id: userId } });
  if (!user) {
    throw new ApiError(404, 'USER_NOT_FOUND', 'Akun pengguna tidak ditemukan.');
  }

  const amount = Number(delta);
  if (!Number.isFinite(amount) || amount === 0) {
    throw new ApiError(400, 'VALIDATION_ERROR', 'Perubahan saldo tidak valid.');
  }

  const newBalance = Number(user.walletBalance) + amount;
  if (newBalance < 0) {
    throw new ApiError(
      400,
      'INSUFFICIENT_BALANCE',
      insufficientMessage || 'Saldo Hearts Pay tidak mencukupi.'
    );
  }

  await tx.user.update({
    where: { id: userId },
    data: { walletBalance: newBalance },
  });

  await tx.walletTransaction.create({
    data: {
      userId,
      orderId,
      auctionId,
      type,
      amountIdr: amount,
      balanceAfter: newBalance,
      description,
    },
  });

  return newBalance;
}

async function debitAuctionHold(tx, { userId, amount, auctionId, description }) {
  return adjustWalletBalance(tx, {
    userId,
    delta: -Math.abs(Number(amount)),
    type: 'AUCTION_HOLD',
    auctionId,
    description,
    insufficientMessage: 'Saldo Hearts Pay tidak mencukupi untuk menahan dana lelang ini.',
  });
}

async function refundAuctionHold(
  tx,
  { userId, amount, auctionId, type = 'AUCTION_REFUND', description }
) {
  if (!userId || Number(amount) <= 0) return null;
  const user = await tx.user.findUnique({ where: { id: userId } });
  if (!user) return null;

  return adjustWalletBalance(tx, {
    userId,
    delta: Math.abs(Number(amount)),
    type,
    auctionId,
    description,
  });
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
    isTimedDrop: product.isTimedDrop,
    isRare: product.isRare,
    dropTimeUtc: product.dropTimeUtc,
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
    heldAmountIdr: toNumberOrNull(auction.heldAmountIdr) ?? 0,
    winnerId: auction.winnerId,
    winningBidIdr: toNumberOrNull(auction.winningBidIdr),
    paymentDeadlineUtc: auction.paymentDeadlineUtc,
    paymentDefaultedAt: auction.paymentDefaultedAt,
    rejectionCode: auction.rejectionCode,
    resubmitCount: auction.resubmitCount ?? 0,
    maxResubmits: MAX_AUCTION_RESUBMITS,
    canResubmit: canResubmitAuction(auction),
    antiSnipingExtensions: auction.antiSnipingExtensions ?? 0,
    reviewNote: auction.reviewNote,
    sellerNote: auction.sellerNote,
    requestedBy: auction.requestedBy || undefined,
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
    await tx.product.update({
      where: { id: auction.productId },
      data: { status: 'AVAILABLE' },
    });
    return tx.auction.update({
      where: { id: auction.id },
      data: {
        status: 'EXPIRED',
        heldAmountIdr: 0,
        finalizedAt: now,
      },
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
    data: { status: 'IN_ESCROW' },
  });

  const updated = await tx.auction.update({
    where: { id: auction.id },
    data: {
      status: 'PENDING_PAYMENT',
      currentBidIdr: topBid.amountIdr,
      currentBidderId: topBid.bidderId,
      winnerId: topBid.bidderId,
      winningBidIdr: topBid.amountIdr,
      paymentDeadlineUtc: new Date(now.getTime() + PAYMENT_WINDOW_MS),
      paymentDefaultedAt: null,
      finalizedAt: now,
    },
  });

  await createNotification(tx, {
    userId: topBid.bidderId,
    title: 'Kamu memenangkan lelang!',
    body: `Lelang #${auctionShortId(auction.id)} dimenangkan dengan Rp${Number(topBid.amountIdr).toLocaleString('id-ID')}. Selesaikan pembayaran dalam 24 jam.`,
    metadata: { auctionId: auction.id, productId: auction.productId },
  });
  await createNotification(tx, {
    userId: auction.requestedById,
    title: 'Lelang selesai',
    body: `Lelang #${auctionShortId(auction.id)} berakhir dengan penawaran tertinggi Rp${Number(topBid.amountIdr).toLocaleString('id-ID')}.`,
    metadata: { auctionId: auction.id, productId: auction.productId },
  });

  return updated;
}

async function expirePendingPayment(tx, auction, now) {
  const held = Number(auction.heldAmountIdr || 0);
  const winnerId = auction.winnerId;
  const shortId = auctionShortId(auction.id);

  if (winnerId && held > 0) {
    await refundAuctionHold(tx, {
      userId: winnerId,
      amount: held,
      auctionId: auction.id,
      description: `Pengembalian dana lelang #${shortId} karena melewati batas pembayaran.`,
    });
  }

  if (winnerId) {
    await tx.user.update({
      where: { id: winnerId },
      data: {
        auctionDefaultCount: { increment: 1 },
        isAuctionBlacklisted: true,
        auctionBlacklistedAt: now,
        auctionBlacklistReason: `Tidak menyelesaikan pembayaran lelang #${shortId} dalam 24 jam.`,
      },
    });
  }

  await tx.product.updateMany({
    where: { id: auction.productId, status: 'IN_ESCROW' },
    data: { status: 'AVAILABLE' },
  });

  const updated = await tx.auction.update({
    where: { id: auction.id },
    data: {
      status: 'EXPIRED',
      heldAmountIdr: 0,
      paymentDefaultedAt: now,
      finalizedAt: now,
    },
  });

  if (winnerId) {
    await createNotification(tx, {
      userId: winnerId,
      title: 'Pembayaran lelang hangus',
      body: `Batas pembayaran lelang #${shortId} terlewat. Akun lelang kamu dibatasi sementara.`,
      metadata: { auctionId: auction.id },
    });
  }

  return updated;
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

  if (
    auction.status === 'PENDING_PAYMENT' &&
    auction.paymentDeadlineUtc &&
    now >= new Date(auction.paymentDeadlineUtc)
  ) {
    return expirePendingPayment(tx, auction, now);
  }

  return auction;
}

let syncPromise = null;

/**
 * Finalizes ended auctions and activates scheduled ones. Safe to call on every read.
 * Single-flight so the scheduler and request handlers cannot race the same rows.
 */
async function syncAuctionStates() {
  if (syncPromise) return syncPromise;

  syncPromise = (async () => {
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
      try {
        await prisma.$transaction(async (tx) => {
          const locked = await lockAuction(tx, item.id);
          await applyTimeState(tx, locked, now);
        });
      } catch (error) {
        console.error(`syncAuctionStates failed for auction ${item.id}:`, error);
      }
    }
  })();

  try {
    return await syncPromise;
  } finally {
    syncPromise = null;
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
      requestedBy: {
        select: { id: true, username: true, fullName: true, avatarUrl: true },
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

    if (bidder.isAuctionBlacklisted) {
      const reason = bidder.auctionBlacklistReason
        ? ` Alasan: ${bidder.auctionBlacklistReason}`
        : '';
      throw new ApiError(
        403,
        'AUCTION_BLACKLISTED',
        `Akun Anda diblokir dari lelang.${reason}`
      );
    }

    const previousBidderId = auction.currentBidderId;
    const previousHeld = Number(auction.heldAmountIdr || 0);
    const sameBidder = previousBidderId === bidderId;
    const requiredHold = sameBidder ? amount - previousHeld : amount;

    if (requiredHold <= 0) {
      throw new ApiError(400, 'VALIDATION_ERROR', 'Nominal tawaran tidak menambah dana yang perlu ditahan.');
    }

    if (Number(bidder.walletBalance) < requiredHold) {
      throw new ApiError(
        400,
        'INSUFFICIENT_BALANCE',
        'Saldo Hearts Pay tidak mencukupi untuk menahan dana tawaran ini.'
      );
    }

    if (previousBidderId && !sameBidder && previousHeld > 0) {
      await refundAuctionHold(tx, {
        userId: previousBidderId,
        amount: previousHeld,
        auctionId: auction.id,
        description: `Pengembalian dana lelang #${auctionShortId(auction.id)} karena tersaingi.`,
      });
    }

    const balanceAfterDebit = await debitAuctionHold(tx, {
      userId: bidderId,
      amount: requiredHold,
      auctionId: auction.id,
      description: `Penahanan dana tawaran lelang #${auctionShortId(auction.id)}.`,
    });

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

    let nextEndsAt = auction.endsAtUtc ? new Date(auction.endsAtUtc) : null;
    let extended = false;
    if (nextEndsAt && nextEndsAt.getTime() - now.getTime() <= ANTI_SNIPING_WINDOW_MS) {
      nextEndsAt = new Date(now.getTime() + ANTI_SNIPING_EXTENSION_MS);
      extended = true;
    }

    const updateData = {
      currentBidIdr: amount,
      currentBidderId: bidderId,
      heldAmountIdr: amount,
      status: 'ACTIVE',
    };
    if (nextEndsAt) updateData.endsAtUtc = nextEndsAt;
    if (extended) updateData.antiSnipingExtensions = { increment: 1 };

    const updatedAuction = await tx.auction.update({
      where: { id: auction.id },
      data: updateData,
    });

    return {
      auction: formatAuction(updatedAuction),
      bid: formatBid(bid),
      minimumNextBid: minimumNextBid(updatedAuction),
      walletBalance: balanceAfterDebit,
      endsAtUtc: updatedAuction.endsAtUtc,
      extended,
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
    const heldAmount = Number(auction.heldAmountIdr || 0);

    const buyer = await tx.user.findUnique({ where: { id: buyerId } });
    if (!buyer) {
      throw new ApiError(404, 'USER_NOT_FOUND', 'Akun pembeli tidak ditemukan.');
    }

    if (buyer.isAuctionBlacklisted) {
      const reason = buyer.auctionBlacklistReason
        ? ` Alasan: ${buyer.auctionBlacklistReason}`
        : '';
      throw new ApiError(
        403,
        'AUCTION_BLACKLISTED',
        `Akun Anda diblokir dari lelang sehingga tidak dapat menyelesaikan pembayaran ini.${reason}`
      );
    }

    if (Number(buyer.walletBalance) + heldAmount < netPaidIdr) {
      throw new ApiError(
        400,
        'INSUFFICIENT_BALANCE',
        'Saldo Hearts Pay tidak mencukupi untuk pembayaran lelang ini.'
      );
    }

    const order = await tx.order.create({
      data: {
        productId: product.id,
        buyerId,
        sellerId: product.sellerId,
        auctionId: auction.id,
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

    if (heldAmount > 0) {
      await refundAuctionHold(tx, {
        userId: buyerId,
        amount: heldAmount,
        auctionId: auction.id,
        type: 'AUCTION_RELEASE',
        description: `Pelepasan dana hold lelang #${auctionShortId(auction.id)} sebelum pembayaran.`,
      });
    }

    const shippingLabel =
      shippingCost > 0
        ? ` + Ongkir Rp${shippingCost.toLocaleString('id-ID')}`
        : ' (Gratis Ongkir)';
    const newBalance = await adjustWalletBalance(tx, {
      userId: buyerId,
      delta: -netPaidIdr,
      type: 'ESCROW_HOLD',
      auctionId: auction.id,
      orderId: order.id,
      description: `Escrow hold pemenang lelang #${order.id.slice(0, 8)}${shippingLabel}`,
      insufficientMessage: 'Saldo Hearts Pay tidak mencukupi untuk pembayaran lelang ini.',
    });

    await tx.auction.update({
      where: { id: auction.id },
      data: {
        status: 'SETTLED',
        heldAmountIdr: 0,
        paymentDefaultedAt: null,
        finalizedAt: now,
      },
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

    if (!['PENDING', 'SCHEDULED', 'ACTIVE', 'PENDING_PAYMENT'].includes(auction.status)) {
      throw new ApiError(409, 'AUCTION_NOT_CANCELLABLE', 'Lelang ini tidak dapat dibatalkan.');
    }

    const held = Number(auction.heldAmountIdr || 0);
    const holderId = auction.currentBidderId;
    if (holderId && held > 0) {
      await refundAuctionHold(tx, {
        userId: holderId,
        amount: held,
        auctionId: auction.id,
        description: `Pengembalian dana lelang #${auctionShortId(auction.id)} karena lelang dibatalkan.`,
      });
    }

    await tx.product.updateMany({
      where: { id: auction.productId, status: 'IN_ESCROW' },
      data: { status: 'AVAILABLE' },
    });

    return tx.auction.update({
      where: { id: auction.id },
      data: {
        status: 'CANCELLED',
        heldAmountIdr: 0,
        finalizedAt: new Date(),
      },
    });
  });
}

async function resubmitAuction({ auctionId, sellerId, proposedStartPrice, note }) {
  const price = Number(proposedStartPrice);

  return prisma.$transaction(async (tx) => {
    const auction = await tx.auction.findUnique({
      where: { id: auctionId },
      include: { product: true },
    });

    if (!auction) {
      throw new ApiError(404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    if (auction.requestedById !== sellerId) {
      throw new ApiError(403, 'FORBIDDEN', 'Hanya penjual pengaju yang dapat mengajukan ulang lelang.');
    }

    if (!auction.product) {
      throw new ApiError(404, 'PRODUCT_NOT_FOUND', 'Produk lelang tidak ditemukan.');
    }

    if (!auction.product.isRare) {
      throw new ApiError(409, 'AUCTION_NOT_RARE', 'Produk ini belum dinilai rare oleh admin.');
    }

    if (auction.product.status !== 'AVAILABLE') {
      throw new ApiError(409, 'PRODUCT_UNAVAILABLE', 'Produk tidak tersedia untuk diajukan ulang.');
    }

    if ((auction.resubmitCount || 0) >= MAX_AUCTION_RESUBMITS) {
      throw new ApiError(409, 'RESUBMIT_LIMIT_REACHED', 'Batas pengajuan ulang lelang sudah tercapai.');
    }

    const canResubmitStatus =
      auction.status === 'EXPIRED' ||
      (auction.status === 'CANCELLED' &&
        (auction.rejectionCode == null || auction.rejectionCode === 'PRICE_NOT_SUITABLE'));
    if (!canResubmitStatus) {
      throw new ApiError(409, 'AUCTION_NOT_RESUBMITTABLE', 'Sesi lelang ini tidak dapat diajukan ulang.');
    }

    if (!Number.isFinite(price) || price <= 0) {
      throw new ApiError(400, 'VALIDATION_ERROR', 'Harga awal usulan harus lebih dari 0.');
    }

    await tx.auctionBid.deleteMany({ where: { auctionId: auction.id } });

    const updated = await tx.auction.update({
      where: { id: auction.id },
      data: {
        proposedStartPrice: price,
        sellerNote: note ? String(note).trim() : null,
        status: 'PENDING',
        startingPriceIdr: null,
        bidIncrementIdr: null,
        startsAtUtc: null,
        endsAtUtc: null,
        currentBidIdr: null,
        currentBidderId: null,
        heldAmountIdr: 0,
        winnerId: null,
        winningBidIdr: null,
        paymentDeadlineUtc: null,
        paymentDefaultedAt: null,
        rejectionCode: null,
        reviewNote: null,
        finalizedAt: null,
        antiSnipingExtensions: 0,
        resubmitCount: { increment: 1 },
      },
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
        requestedBy: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
        _count: { select: { bids: true } },
      },
    });

    return formatAuction(updated);
  });
}

module.exports = {
  PAYMENT_WINDOW_MS,
  ANTI_SNIPING_WINDOW_MS,
  ANTI_SNIPING_EXTENSION_MS,
  MAX_AUCTION_RESUBMITS,
  formatAuction,
  getAuctionDetail,
  placeBid,
  checkoutAuction,
  cancelAuction,
  forceCloseAuction,
  resubmitAuction,
  assertProductNotAuctionLocked,
  syncAuctionStates,
  effectiveStartingPrice,
  minimumNextBid,
};
