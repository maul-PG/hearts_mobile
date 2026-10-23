const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { validateBody } = require('../middlewares/validate.middleware');
const {
  formatAuction,
  getAuctionDetail,
  placeBid,
  checkoutAuction,
  resubmitAuction,
  syncAuctionStates,
} = require('../services/auction.service');

const router = express.Router();

const requestAuctionSchema = z.object({
  productId: z.string().uuid('Produk tidak valid'),
  proposedStartPrice: z.number().positive('Harga awal usulan harus lebih dari 0'),
  note: z.string().max(255, 'Catatan maksimal 255 karakter').optional(),
});

const resubmitAuctionSchema = z.object({
  proposedStartPrice: z.number().positive('Harga awal usulan harus lebih dari 0'),
  note: z.string().max(255, 'Catatan maksimal 255 karakter').optional(),
});

const placeBidSchema = z.object({
  amountIdr: z.number().positive('Nominal tawaran harus lebih dari 0'),
});

const checkoutAuctionSchema = z.object({
  shippingAddressId: z.string().uuid().optional().nullable(),
  courierName: z.string().max(50).optional(),
  shippingCostIdr: z.number().min(0).optional(),
  currencyUsed: z.string().max(10).optional(),
});

const publicHiddenFilter = {
  NOT: {
    OR: [
      { status: 'PENDING' },
      { status: 'CANCELLED', rejectionCode: { not: null } },
    ],
  },
};

function parseStatusFilter(status) {
  switch ((status || 'active').toLowerCase()) {
    case 'upcoming':
      return { status: 'SCHEDULED' };
    case 'ended':
      return {
        AND: [
          { status: { in: ['PENDING_PAYMENT', 'SETTLED', 'EXPIRED', 'CANCELLED'] } },
          publicHiddenFilter,
        ],
      };
    case 'all':
      return publicHiddenFilter;
    case 'active':
    default:
      return { status: 'ACTIVE' };
  }
}

const auctionInclude = {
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
};

// GET /api/auctions?status=active|upcoming|ended|all
router.get('/', async (req, res) => {
  try {
    await syncAuctionStates();

    const limit = Math.min(Math.max(parseInt(req.query.limit, 10) || 50, 1), 100);
    const auctions = await prisma.auction.findMany({
      where: parseStatusFilter(req.query.status),
      orderBy: [{ startsAtUtc: 'asc' }, { createdAt: 'desc' }],
      take: limit,
      include: auctionInclude,
    });

    return sendSuccess(res, {
      serverTimeUtc: new Date().toISOString(),
      auctions: auctions.map((auction) => formatAuction(auction)),
    });
  } catch (error) {
    console.error('GET /auctions error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar lelang.');
  }
});

// GET /api/auctions/my-auctions
router.get('/my-auctions', requireAuth, async (req, res) => {
  try {
    await syncAuctionStates();

    const auctions = await prisma.auction.findMany({
      where: { requestedById: req.user.id },
      orderBy: { createdAt: 'desc' },
      include: auctionInclude,
    });

    return sendSuccess(res, {
      auctions: auctions.map((auction) => formatAuction(auction)),
    });
  } catch (error) {
    console.error('GET /auctions/my-auctions error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat pengajuan lelang Anda.');
  }
});
const auctionIdSchema = z.string().uuid();

// GET /api/auctions/my-bids — seluruh history lelang yang pernah diikuti user
router.get('/my-bids', requireAuth, async (req, res) => {
  try {
    await syncAuctionStates();

    const bids = await prisma.auctionBid.findMany({
      where: { bidderId: req.user.id },
      orderBy: [{ amountIdr: 'desc' }, { createdAt: 'desc' }],
      include: { auction: { include: auctionInclude } },
    });

    const highestBidByAuction = new Map();
    for (const bid of bids) {
      if (!highestBidByAuction.has(bid.auctionId)) {
        highestBidByAuction.set(bid.auctionId, bid);
      }
    }

    const history = [...highestBidByAuction.values()].map((bid) => {
      const auction = bid.auction;
      let myStatus = 'LOST';

      if (auction.status === 'PENDING_PAYMENT' && auction.winnerId === req.user.id) {
        myStatus = 'PAYMENT_DUE';
      } else if (auction.status === 'SETTLED' && auction.winnerId === req.user.id) {
        myStatus = 'WON';
      } else if (auction.status === 'EXPIRED' && auction.winnerId === req.user.id) {
        myStatus = auction.paymentDefaultedAt ? 'PAYMENT_EXPIRED' : 'LOST';
      } else if (auction.status === 'CANCELLED') {
        myStatus = 'CANCELLED';
      } else if (
        ['ACTIVE', 'SCHEDULED'].includes(auction.status) &&
        auction.currentBidderId === req.user.id
      ) {
        myStatus = 'WINNING';
      } else if (['ACTIVE', 'SCHEDULED'].includes(auction.status)) {
        myStatus = 'OUTBID';
      }

      return {
        ...formatAuction(auction),
        myBidIdr: Number(bid.amountIdr),
        myBidCreatedAt: bid.createdAt,
        myBidIsWinning: bid.isWinning,
        myStatus,
      };
    });

    return sendSuccess(res, {
      serverTimeUtc: new Date().toISOString(),
      bids: history,
    });
  } catch (error) {
    console.error('GET /auctions/my-bids error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat history bid Anda.');
  }
});

// GET /api/auctions/product/:productId
router.get('/product/:productId', async (req, res) => {
  try {
    await syncAuctionStates();

    const auction = await prisma.auction.findUnique({
      where: { productId: req.params.productId },
      include: auctionInclude,
    });

    return sendSuccess(res, {
      serverTimeUtc: new Date().toISOString(),
      auction: auction ? formatAuction(auction) : null,
    });
  } catch (error) {
    console.error('GET /auctions/product/:productId error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat lelang produk.');
  }
});

// GET /api/auctions/:id
router.get('/:id', async (req, res) => {
  const parsedId = auctionIdSchema.safeParse(req.params.id);
  if (!parsedId.success) {
    return sendError(res, 400, 'INVALID_AUCTION_ID', 'ID sesi lelang tidak valid.');
  }

  try {
    const auction = await getAuctionDetail(parsedId.data);
    if (!auction) {
      return sendError(res, 404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    return sendSuccess(res, {
      serverTimeUtc: new Date().toISOString(),
      auction,
    });
  } catch (error) {
    console.error('GET /auctions/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat detail lelang.');
  }
});

// POST /api/auctions (seller request)
router.post('/', requireAuth, validateBody(requestAuctionSchema), async (req, res) => {
  try {
    const { productId, proposedStartPrice, note } = req.body;

    const product = await prisma.product.findUnique({ where: { id: productId } });
    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan.');
    }

    if (product.sellerId !== req.user.id) {
      return sendError(res, 403, 'FORBIDDEN', 'Hanya penjual produk yang dapat mengajukan lelang.');
    }

    if (product.status !== 'AVAILABLE') {
      return sendError(res, 409, 'PRODUCT_UNAVAILABLE', 'Hanya produk berstatus AVAILABLE yang dapat dilelang.');
    }

    const existingAuction = await prisma.auction.findUnique({ where: { productId } });
    if (existingAuction) {
      return sendError(res, 409, 'AUCTION_ALREADY_EXISTS', 'Produk ini sudah memiliki sesi lelang.');
    }

    const auction = await prisma.auction.create({
      data: {
        productId,
        requestedById: req.user.id,
        proposedStartPrice,
        sellerNote: note || null,
        status: 'PENDING',
      },
      include: auctionInclude,
    });

    return sendSuccess(res, { auction: formatAuction(auction) }, 201);
  } catch (error) {
    console.error('POST /auctions error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengajukan lelang.');
  }
});

// POST /api/auctions/:id/resubmit
router.post('/:id/resubmit', requireAuth, validateBody(resubmitAuctionSchema), async (req, res) => {
  try {
    const auction = await resubmitAuction({
      auctionId: req.params.id,
      sellerId: req.user.id,
      proposedStartPrice: req.body.proposedStartPrice,
      note: req.body.note,
    });

    return sendSuccess(res, { auction });
  } catch (error) {
    if (error.statusCode && error.code) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /auctions/:id/resubmit error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengajukan ulang lelang.');
  }
});

// POST /api/auctions/:id/bids
router.post('/:id/bids', requireAuth, validateBody(placeBidSchema), async (req, res) => {
  try {
    const result = await placeBid({
      auctionId: req.params.id,
      bidderId: req.user.id,
      amountIdr: req.body.amountIdr,
    });

    return sendSuccess(res, result, 201);
  } catch (error) {
    if (error.statusCode && error.code) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /auctions/:id/bids error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengirim tawaran lelang.');
  }
});

// POST /api/auctions/:id/checkout
router.post('/:id/checkout', requireAuth, validateBody(checkoutAuctionSchema), async (req, res) => {
  try {
    const result = await checkoutAuction({
      auctionId: req.params.id,
      buyerId: req.user.id,
      shippingAddressId: req.body.shippingAddressId,
      courierName: req.body.courierName,
      shippingCostIdr: req.body.shippingCostIdr,
      currencyUsed: req.body.currencyUsed,
    });

    return sendSuccess(res, result, 201);
  } catch (error) {
    if (error.statusCode && error.code) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /auctions/:id/checkout error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses pembayaran lelang.');
  }
});

module.exports = router;
