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
  startingPriceIdr: z.number().positive('Harga awal harus lebih dari 0').optional(),
  bidIncrementIdr: z.number().positive('Kelipatan bid harus lebih dari 0').optional(),
  startsAtUtc: z.coerce.date().optional(),
  endsAtUtc: z.coerce.date().optional(),
  reviewNote: z.string().max(255).optional(),
});

const updateUserSchema = z.object({
  role: z.enum(['USER', 'ADMIN']).optional(),
  isKycVerified: z.boolean().optional(),
});

// GET /api/admin/stats
router.get('/stats', async (req, res) => {
  try {
    await syncAuctionStates();

    const [statusGroups, totalBids, settledAgg, totalUsers, pendingKyc, activeProducts] = await Promise.all([
      prisma.auction.groupBy({ by: ['status'], _count: { _all: true } }),
      prisma.auctionBid.count(),
      prisma.auction.aggregate({
        where: { status: 'SETTLED' },
        _sum: { winningBidIdr: true },
      }),
      prisma.user.count(),
      prisma.user.count({ where: { isKycVerified: false } }),
      prisma.product.count({ where: { status: 'AVAILABLE' } }),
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
      settledAuctions: auctionsByStatus.SETTLED || 0,
      totalBids,
      gmvIdr: Number(settledAgg._sum.winningBidIdr || 0),
      totalUsers,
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
    const where = status && status !== 'ALL' ? { status } : {};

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
    const { action, startingPriceIdr, bidIncrementIdr, startsAtUtc, endsAtUtc, reviewNote } = req.body;

    const existing = await prisma.auction.findUnique({ where: { id: req.params.id } });
    if (!existing) {
      return sendError(res, 404, 'AUCTION_NOT_FOUND', 'Sesi lelang tidak ditemukan.');
    }

    if (['SETTLED', 'CANCELLED'].includes(existing.status)) {
      return sendError(res, 409, 'AUCTION_FINALIZED', 'Lelang yang sudah selesai atau dibatalkan tidak dapat diubah.');
    }

    if (action === 'reject') {
      const rejected = await prisma.auction.update({
        where: { id: existing.id },
        data: {
          status: 'CANCELLED',
          reviewNote: reviewNote || 'Pengajuan lelang ditolak admin.',
          finalizedAt: new Date(),
        },
        include: auctionInclude,
      });
      return sendSuccess(res, { auction: formatAuction(rejected) });
    }

    const nextStartingPrice = startingPriceIdr ?? (existing.startingPriceIdr ? Number(existing.startingPriceIdr) : null);
    const nextIncrement = bidIncrementIdr ?? (existing.bidIncrementIdr ? Number(existing.bidIncrementIdr) : null);
    const nextStartsAt = startsAtUtc ?? existing.startsAtUtc;
    const nextEndsAt = endsAtUtc ?? existing.endsAtUtc;

    if (!nextStartingPrice || !nextIncrement || !nextStartsAt || !nextEndsAt) {
      return sendError(
        res,
        400,
        'VALIDATION_ERROR',
        'Harga awal, kelipatan bid, jam buka, dan jam tutup wajib diisi untuk menyetujui lelang.'
      );
    }

    if (new Date(nextEndsAt) <= new Date(nextStartsAt)) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Jam tutup harus setelah jam buka.');
    }

    if (existing.currentBidIdr && Number(nextStartingPrice) > Number(existing.currentBidIdr)) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Harga awal tidak boleh melebihi bid tertinggi saat ini.');
    }

    const now = new Date();
    let nextStatus = existing.status;

    if (action === 'approve') {
      if (now >= new Date(nextEndsAt)) {
        return sendError(res, 400, 'VALIDATION_ERROR', 'Jam tutup yang dipilih sudah lewat.');
      }
      nextStatus = now >= new Date(nextStartsAt) ? 'ACTIVE' : 'SCHEDULED';
    }

    const updated = await prisma.auction.update({
      where: { id: existing.id },
      data: {
        startingPriceIdr: nextStartingPrice,
        bidIncrementIdr: nextIncrement,
        startsAtUtc: nextStartsAt,
        endsAtUtc: nextEndsAt,
        status: nextStatus,
        reviewNote: reviewNote ?? existing.reviewNote,
      },
      include: auctionInclude,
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
    const { role, isKycVerified } = req.body;

    if (req.params.id === req.user.id && role === 'USER') {
      return sendError(res, 400, 'CANNOT_DEMOTE_SELF', 'Admin tidak dapat menurunkan role dirinya sendiri.');
    }

    const user = await prisma.user.update({
      where: { id: req.params.id },
      data: {
        ...(role !== undefined ? { role } : {}),
        ...(isKycVerified !== undefined ? { isKycVerified } : {}),
      },
      select: {
        id: true,
        fullName: true,
        username: true,
        email: true,
        role: true,
        isKycVerified: true,
        walletBalance: true,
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
