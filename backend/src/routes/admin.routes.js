const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth, requireAdmin } = require('../middlewares/auth.middleware');
const { validateBody } = require('../middlewares/validate.middleware');
const {
  formatAuction,
  cancelAuction,
  forceCloseAuction,
  syncAuctionStates,
} = require('../services/auction.service');

const router = express.Router();

router.use(requireAuth, requireAdmin);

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

const updateAuctionSchema = z.object({
  action: z.enum(['approve', 'reject', 'update']).default('update'),
  bidIncrementIdr: z.number().positive('Kelipatan bid harus lebih dari 0').optional(),
  startsAtUtc: z.coerce.date().optional(),
  endsAtUtc: z.coerce.date().optional(),
  isRare: z.boolean().optional(),
  rejectionCode: z.enum(['PRICE_NOT_SUITABLE', 'NOT_RARE', 'OTHER']).optional(),
  reviewNote: z.string().max(255).optional(),
});

const updateUserSchema = z.object({
  role: z.enum(['USER', 'ADMIN']).optional(),
  isKycVerified: z.boolean().optional(),
  isAuctionBlacklisted: z.boolean().optional(),
  auctionBlacklistReason: z.string().max(255).optional().nullable(),
});

// GET /api/admin/stats
router.get('/stats', async (req, res) => {
  try {
    await syncAuctionStates();

    const [
      statusGroups,
      totalBids,
      settledAgg,
      totalUsers,
      pendingKyc,
      activeProducts,
      blacklistedUsers,
    ] = await Promise.all([
      prisma.auction.groupBy({ by: ['status'], _count: { _all: true } }),
      prisma.auctionBid.count(),
      prisma.auction.aggregate({
        where: { status: 'SETTLED' },
        _sum: { winningBidIdr: true },
      }),
      prisma.user.count(),
      prisma.user.count({ where: { isKycVerified: false } }),
      prisma.product.count({ where: { status: 'AVAILABLE' } }),
      prisma.user.count({ where: { isAuctionBlacklisted: true } }),
    ]);

    const auctionsByStatus = statusGroups.reduce((acc, group) => {
      acc[group.status] = group._count._all;
      return acc;
    }, {});

    return sendSuccess(res, {
      auctionsByStatus,
      pendingAuctions: auctionsByStatus.PENDING || 0,
      activeAuctions: auctionsByStatus.ACTIVE || 0,
      scheduledAuctions: auctionsByStatus.SCHEDULED || 0,
      pendingPaymentAuctions: auctionsByStatus.PENDING_PAYMENT || 0,
      settledAuctions: auctionsByStatus.SETTLED || 0,
      totalBids,
      gmvIdr: Number(settledAgg._sum.winningBidIdr || 0),
      totalUsers,
      blacklistedUsers,
      pendingKyc,
      activeProducts,
      serverTimeUtc: new Date().toISOString(),
    });
  } catch (error) {
    console.error('GET /admin/stats error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat statistik admin.');
  }
});

// GET /api/admin/auctions?status=PENDING
router.get('/auctions', async (req, res) => {
  try {
    await syncAuctionStates();

    const status = req.query.status ? String(req.query.status).toUpperCase() : null;
    let where = {};
    if (status === 'REJECTED') {
      where = { status: 'CANCELLED', rejectionCode: { not: null } };
    } else if (status && status !== 'ALL') {
      where = { status };
    }

    const auctions = await prisma.auction.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: 100,
      include: auctionInclude,
    });

    return sendSuccess(res, {
      auctions: auctions.map((auction) => formatAuction(auction)),
    });
  } catch (error) {
    console.error('GET /admin/auctions error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar lelang admin.');
  }
});

// PATCH /api/admin/auctions/:id
router.patch('/auctions/:id', validateBody(updateAuctionSchema), async (req, res) => {
  try {
    const { action, bidIncrementIdr, startsAtUtc, endsAtUtc, isRare, rejectionCode, reviewNote } =
      req.body;

    const existing = await prisma.auction.findUnique({
      where: { id: req.params.id },
      include: { product: true },
    });
    if (!existing) {
      return sendError(res, 404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    if (action === 'approve' || action === 'reject') {
      if (existing.status !== 'PENDING') {
        return sendError(
          res,
          409,
          'AUCTION_NOT_PENDING',
          'Hanya pengajuan berstatus PENDING yang dapat disetujui atau ditolak.'
        );
      }
    }

    if (action === 'update' && !['PENDING', 'SCHEDULED', 'ACTIVE'].includes(existing.status)) {
      return sendError(res, 409, 'AUCTION_FINALIZED', 'Sesi lelang ini tidak dapat diubah lagi.');
    }

    if (action === 'reject') {
      if (!rejectionCode) {
        return sendError(res, 400, 'VALIDATION_ERROR', 'Alasan penolakan wajib dipilih.');
      }

      const nextRare =
        rejectionCode === 'NOT_RARE'
          ? false
          : isRare !== undefined
            ? isRare
            : Boolean(existing.product?.isRare);

      const rejected = await prisma.$transaction(async (tx) => {
        await tx.product.update({
          where: { id: existing.productId },
          data: { isRare: nextRare },
        });

        return tx.auction.update({
          where: { id: existing.id },
          data: {
            status: 'CANCELLED',
            rejectionCode,
            reviewNote: reviewNote || 'Pengajuan lelang ditolak admin.',
            startingPriceIdr: null,
            bidIncrementIdr: null,
            startsAtUtc: null,
            endsAtUtc: null,
            heldAmountIdr: 0,
            finalizedAt: new Date(),
          },
          include: auctionInclude,
        });
      });

      return sendSuccess(res, { auction: formatAuction(rejected) });
    }

    const nextStartingPrice =
      action === 'approve'
        ? Number(existing.proposedStartPrice)
        : existing.startingPriceIdr
          ? Number(existing.startingPriceIdr)
          : null;
    const nextIncrement =
      bidIncrementIdr ?? (existing.bidIncrementIdr ? Number(existing.bidIncrementIdr) : null);
    const nextStartsAt = startsAtUtc ?? existing.startsAtUtc;
    const nextEndsAt = endsAtUtc ?? existing.endsAtUtc;

    if (action === 'approve' && (!nextStartingPrice || !nextIncrement || !nextStartsAt || !nextEndsAt)) {
      return sendError(
        res,
        400,
        'VALIDATION_ERROR',
        'Harga usulan seller, kelipatan bid, jam buka, dan jam tutup wajib tersedia untuk menyetujui lelang.'
      );
    }

    if (action === 'update' && (!nextIncrement || !nextStartsAt || !nextEndsAt)) {
      return sendError(
        res,
        400,
        'VALIDATION_ERROR',
        'Kelipatan bid, jam buka, dan jam tutup wajib diisi.'
      );
    }

    if (action === 'approve' && isRare !== true) {
      return sendError(
        res,
        400,
        'AUCTION_NOT_RARE',
        'Tandai produk sebagai rare terlebih dahulu, atau tolak pengajuan dengan alasan NOT_RARE.'
      );
    }

    if (new Date(nextEndsAt) <= new Date(nextStartsAt)) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Jam tutup harus setelah jam buka.');
    }

    const now = new Date();
    if (now >= new Date(nextEndsAt)) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Jam tutup yang dipilih sudah lewat.');
    }

    if (
      existing.currentBidIdr &&
      nextStartingPrice &&
      Number(nextStartingPrice) > Number(existing.currentBidIdr)
    ) {
      return sendError(
        res,
        400,
        'VALIDATION_ERROR',
        'Harga awal tidak boleh melebihi bid tertinggi saat ini.'
      );
    }

    let nextStatus = existing.status;
    if (action === 'approve') {
      nextStatus = now >= new Date(nextStartsAt) ? 'ACTIVE' : 'SCHEDULED';
    }

    const updated = await prisma.$transaction(async (tx) => {
      if (action === 'approve' || isRare !== undefined) {
        await tx.product.update({
          where: { id: existing.productId },
          data: { isRare: action === 'approve' ? true : isRare },
        });
      }

      return tx.auction.update({
        where: { id: existing.id },
        data: {
          startingPriceIdr: nextStartingPrice,
          bidIncrementIdr: nextIncrement,
          startsAtUtc: nextStartsAt,
          endsAtUtc: nextEndsAt,
          status: nextStatus,
          rejectionCode: action === 'approve' ? null : existing.rejectionCode,
          reviewNote: reviewNote ?? existing.reviewNote,
        },
        include: auctionInclude,
      });
    });

    return sendSuccess(res, { auction: formatAuction(updated) });
  } catch (error) {
    console.error('PATCH /admin/auctions/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui sesi lelang.');
  }
});

// POST /api/admin/auctions/:id/close
router.post('/auctions/:id/close', async (req, res) => {
  try {
    const auction = await forceCloseAuction(req.params.id);
    return sendSuccess(res, { auction: formatAuction(auction) });
  } catch (error) {
    if (error.statusCode && error.code) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /admin/auctions/:id/close error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menutup lelang.');
  }
});

// POST /api/admin/auctions/:id/cancel
router.post('/auctions/:id/cancel', async (req, res) => {
  try {
    const auction = await cancelAuction(req.params.id);
    return sendSuccess(res, { auction: formatAuction(auction) });
  } catch (error) {
    if (error.statusCode && error.code) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /admin/auctions/:id/cancel error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal membatalkan lelang.');
  }
});

// GET /api/admin/users?search=&role=
router.get('/users', async (req, res) => {
  try {
    const search = (req.query.search || '').toString().trim();
    const role = req.query.role ? String(req.query.role).toUpperCase() : null;

    const where = {};
    if (role && role !== 'ALL') where.role = role;
    if (search) {
      where.OR = [
        { fullName: { contains: search, mode: 'insensitive' } },
        { username: { contains: search, mode: 'insensitive' } },
        { email: { contains: search, mode: 'insensitive' } },
      ];
    }

    const users = await prisma.user.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: 100,
      select: {
        id: true,
        fullName: true,
        username: true,
        email: true,
        role: true,
        isKycVerified: true,
        walletBalance: true,
        isAuctionBlacklisted: true,
        auctionDefaultCount: true,
        auctionBlacklistedAt: true,
        auctionBlacklistReason: true,
        createdAt: true,
      },
    });

    return sendSuccess(res, {
      users: users.map((user) => ({ ...user, walletBalance: Number(user.walletBalance) })),
    });
  } catch (error) {
    console.error('GET /admin/users error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar pengguna.');
  }
});

// PATCH /api/admin/users/:id
router.patch('/users/:id', validateBody(updateUserSchema), async (req, res) => {
  try {
    const { role, isKycVerified, isAuctionBlacklisted, auctionBlacklistReason } = req.body;

    if (req.params.id === req.user.id && role === 'USER') {
      return sendError(res, 400, 'CANNOT_DEMOTE_SELF', 'Admin tidak dapat menurunkan role dirinya sendiri.');
    }

    const blacklistData =
      isAuctionBlacklisted === undefined
        ? {}
        : isAuctionBlacklisted
          ? {
              isAuctionBlacklisted: true,
              auctionBlacklistedAt: new Date(),
              auctionBlacklistReason:
                auctionBlacklistReason?.trim() || 'Diblokir dari lelang oleh admin.',
            }
          : {
              isAuctionBlacklisted: false,
              auctionBlacklistedAt: null,
              auctionBlacklistReason: null,
            };

    const user = await prisma.user.update({
      where: { id: req.params.id },
      data: {
        ...(role !== undefined ? { role } : {}),
        ...(isKycVerified !== undefined ? { isKycVerified } : {}),
        ...blacklistData,
      },
      select: {
        id: true,
        fullName: true,
        username: true,
        email: true,
        role: true,
        isKycVerified: true,
        walletBalance: true,
        isAuctionBlacklisted: true,
        auctionDefaultCount: true,
        auctionBlacklistedAt: true,
        auctionBlacklistReason: true,
      },
    });

    return sendSuccess(res, {
      user: { ...user, walletBalance: Number(user.walletBalance) },
    });
  } catch (error) {
    if (error.code === 'P2025') {
      return sendError(res, 404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
    }
    console.error('PATCH /admin/users/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui pengguna.');
  }
});

// GET /api/admin/orders/disputes
router.get('/orders/disputes', async (req, res) => {
  try {
    const orders = await prisma.order.findMany({
      where: { status: 'DISPUTED' },
      orderBy: { disputedAt: 'desc' },
      take: 50,
      include: {
        product: { select: { id: true, title: true, imageUrl: true } },
        buyer: { select: { id: true, username: true, fullName: true } },
        seller: { select: { id: true, username: true, fullName: true } },
      },
    });

    return sendSuccess(res, {
      orders: orders.map((order) => ({
        ...order,
        amountIdr: Number(order.amountIdr),
        netPaidIdr: Number(order.netPaidIdr),
      })),
    });
  } catch (error) {
    console.error('GET /admin/orders/disputes error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar sengketa.');
  }
});

module.exports = router;
