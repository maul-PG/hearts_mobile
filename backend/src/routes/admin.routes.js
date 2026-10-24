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
const { createNotification } = require('../utils/notification.util');
const { RISK_WINDOW_DAYS, riskWindowStart } = require('../utils/buyerRisk.util');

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
  buyerRiskFlag: z.boolean().optional(),
});

const openingHoursSchema = z.string().max(150).refine((value) => {
  const match = value.match(/(\d{2}):(\d{2})\s*-\s*(\d{2}):(\d{2})/);
  if (!match) return false;
  const [startHour, startMinute, endHour, endMinute] = match.slice(1).map(Number);
  if (startHour > 23 || startMinute > 59 || endHour > 23 || endMinute > 59) return false;
  return endHour * 60 + endMinute > startHour * 60 + startMinute;
}, 'Format jam harus HH:MM-HH:MM dan jam selesai lebih lambat dari jam mulai');

const safeCodSpotSchema = z.object({
  name: z.string().trim().min(3).max(150),
  address: z.string().trim().min(5),
  mapsUrl: z.string().url(),
  latitude: z.number().min(-90).max(90),
  longitude: z.number().min(-180).max(180),
  city: z.string().trim().min(2).max(100),
  openingHours: openingHoursSchema.optional(),
  notes: z.string().max(255).optional(),
});
const resolveOrderSchema = z.object({ resolution: z.enum(['REFUND_BUYER', 'RELEASE_SELLER']), compensationIdr: z.number().min(0).optional().default(0) });

router.get('/safe-cod-spots', async (_req, res) => {
  try {
    const spots = await prisma.safeCodSpot.findMany({ orderBy: [{ city: 'asc' }, { name: 'asc' }] });
    return sendSuccess(res, { spots });
  } catch (error) {
    console.error('GET /admin/safe-cod-spots error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat lokasi Safe COD.');
  }
});

router.post('/safe-cod-spots', validateBody(safeCodSpotSchema), async (req, res) => {
  try {
    const spot = await prisma.$transaction(async (tx) => {
      const created = await tx.safeCodSpot.create({ data: req.body });
      await tx.safeCodSpotAudit.create({
        data: { spotId: created.id, actorId: req.user.id, action: 'CREATE', changes: { after: req.body } },
      });
      return created;
    });
    return sendSuccess(res, { spot }, 201);
  } catch (error) {
    console.error('POST /admin/safe-cod-spots error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menambahkan lokasi Safe COD.');
  }
});

router.get('/safe-cod-spots/:id/audits', async (req, res) => {
  try {
    const audits = await prisma.safeCodSpotAudit.findMany({
      where: { spotId: req.params.id },
      orderBy: { createdAt: 'desc' },
      take: 50,
      include: { actor: { select: { username: true, fullName: true } } },
    });
    return sendSuccess(res, { audits });
  } catch (error) {
    console.error('GET /admin/safe-cod-spots/:id/audits error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat riwayat lokasi Safe COD.');
  }
});

router.patch('/safe-cod-spots/:id', validateBody(safeCodSpotSchema.partial()), async (req, res) => {
  try {
    const existing = await prisma.safeCodSpot.findUnique({ where: { id: req.params.id } });
    if (!existing) return sendError(res, 404, 'SAFE_COD_SPOT_NOT_FOUND', 'Lokasi Safe COD tidak ditemukan.');

    const spot = await prisma.$transaction(async (tx) => {
      const updated = await tx.safeCodSpot.update({ where: { id: req.params.id }, data: req.body });
      const changed = {};
      for (const key of Object.keys(req.body)) {
        if (JSON.stringify(existing[key]) !== JSON.stringify(req.body[key])) {
          changed[key] = { from: existing[key] ?? null, to: req.body[key] ?? null };
        }
      }
      if (Object.keys(changed).length > 0) {
        const action = Object.keys(req.body).length === 1 && req.body.isActive !== undefined ? 'TOGGLE' : 'UPDATE';
        await tx.safeCodSpotAudit.create({
          data: { spotId: updated.id, actorId: req.user.id, action, changes: changed },
        });
      }
      return updated;
    });
    return sendSuccess(res, { spot });
  } catch (error) {
    if (error.code === 'P2025') return sendError(res, 404, 'SAFE_COD_SPOT_NOT_FOUND', 'Lokasi Safe COD tidak ditemukan.');
    console.error('PATCH /admin/safe-cod-spots/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui lokasi Safe COD.');
  }
});

router.get('/escrow', async (req, res) => {
  try {
    const where = { status: { in: ['PAID_IN_ESCROW', 'SHIPPED', 'DISPUTED', 'COD_PAID', 'COD_PROOF_UPLOADED'] } };
    if (req.query.from || req.query.to) {
      where.createdAt = {};
      if (req.query.from) where.createdAt.gte = new Date(String(req.query.from));
      if (req.query.to) where.createdAt.lte = new Date(String(req.query.to));
    }
    if (req.query.type === 'COD') where.fulfillmentMethod = 'COD';
    if (req.query.type === 'DELIVERY') where.fulfillmentMethod = 'DELIVERY';
    if (req.query.status) where.status = String(req.query.status).toUpperCase();
    const orders = await prisma.order.findMany({ where, orderBy: { createdAt: 'desc' }, take: 500, include: { product: { select: { title: true } }, buyer: { select: { username: true } }, seller: { select: { username: true } }, codSpot: true } });
    const transactions = await prisma.walletTransaction.findMany({ where: { orderId: { in: orders.map((order) => order.id) } }, orderBy: { createdAt: 'asc' } });
    return sendSuccess(res, { orders: orders.map((order) => ({ ...order, netPaidIdr: Number(order.netPaidIdr) })), transactions, totalHeldIdr: orders.reduce((sum, order) => sum + Number(order.netPaidIdr), 0) });
  } catch (error) {
    console.error('GET /admin/escrow error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat data escrow.');
  }
});

router.get('/escrow.csv', async (req, res) => {
  try {
    const where = { status: { in: ['PAID_IN_ESCROW', 'SHIPPED', 'DISPUTED', 'COD_PAID', 'COD_PROOF_UPLOADED'] } };
    if (req.query.from || req.query.to) {
      where.createdAt = {};
      if (req.query.from) where.createdAt.gte = new Date(String(req.query.from));
      if (req.query.to) where.createdAt.lte = new Date(String(req.query.to));
    }
    if (req.query.type === 'COD') where.fulfillmentMethod = 'COD';
    if (req.query.type === 'DELIVERY') where.fulfillmentMethod = 'DELIVERY';
    if (req.query.status) where.status = String(req.query.status).toUpperCase();

    const orders = await prisma.order.findMany({ where, orderBy: { createdAt: 'desc' }, include: { product: true, buyer: true, seller: true } });
    const csv = ['order_id,type,status,buyer,seller,amount_idr,discount_idr,shipping_idr,service_fee_idr,net_paid_idr,created_at', ...orders.map((o) => [o.id, o.fulfillmentMethod, o.status, o.buyer.username, o.seller.username, Number(o.amountIdr), Number(o.discountIdr), Number(o.shippingCostIdr), Number(o.serviceFeeIdr), Number(o.netPaidIdr), o.createdAt.toISOString()].map((v) => `"${String(v).replaceAll('"', '""')}"`).join(','))].join('\n');
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', 'attachment; filename="hearts-escrow.csv"');
    return res.send(csv);
  } catch (error) {
    console.error('GET /admin/escrow.csv error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengekspor escrow.');
  }
});

router.post('/orders/:id/resolve', async (req, res) => {
  try {
    const { resolution, compensationIdr } = resolveOrderSchema.parse(req.body);
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order || order.status !== 'DISPUTED') return sendError(res, 409, 'ORDER_NOT_IN_DISPUTE', 'Order tidak ditemukan atau tidak sedang disengketakan.');
      const settled = await prisma.$transaction(async (tx) => {
      const buyer = await tx.user.findUnique({ where: { id: order.buyerId } });
      const seller = await tx.user.findUnique({ where: { id: order.sellerId } });
      if (resolution === 'REFUND_BUYER') {
        const balance = Number(buyer.walletBalance) + Number(order.netPaidIdr);
        await tx.user.update({ where: { id: buyer.id }, data: { walletBalance: balance } });
        await tx.walletTransaction.create({ data: { userId: buyer.id, orderId: order.id, type: 'ESCROW_REFUND', amountIdr: Number(order.netPaidIdr), balanceAfter: balance, description: `Admin refund sengketa #${order.id.slice(0, 8)}` } });
        await tx.order.update({ where: { id: order.id }, data: { status: 'CANCELLED', disputeResolution: resolution } });
        await tx.product.update({ where: { id: order.productId }, data: { status: 'AVAILABLE' } });
        await createNotification(tx, { userId: order.buyerId, title: 'Dispute selesai: refund', body: 'Dana dispute dikembalikan ke saldo buyer.', metadata: { orderId: order.id } });
        await createNotification(tx, { userId: order.sellerId, title: 'Dispute selesai', body: 'Admin memutuskan refund buyer untuk order ini.', metadata: { orderId: order.id } });
        return { status: 'CANCELLED' };
      }
      const held = Number(order.netPaidIdr);
      const compensation = Math.min(compensationIdr, held);
      const buyerRefund = held - compensation;
      const sellerBalance = Number(seller.walletBalance) + compensation;
      const buyerBalance = Number(buyer.walletBalance) + buyerRefund;
      if (compensation > 0) await tx.walletTransaction.create({ data: { userId: seller.id, orderId: order.id, type: 'ESCROW_RELEASE', amountIdr: compensation, balanceAfter: sellerBalance, description: `Kompensasi no-show COD #${order.id.slice(0, 8)}` } });
      await tx.user.update({ where: { id: seller.id }, data: { walletBalance: sellerBalance } });
      await tx.user.update({ where: { id: buyer.id }, data: { walletBalance: buyerBalance } });
      if (buyerRefund > 0) await tx.walletTransaction.create({ data: { userId: buyer.id, orderId: order.id, type: 'ESCROW_REFUND', amountIdr: buyerRefund, balanceAfter: buyerBalance, description: `Sisa refund no-show COD #${order.id.slice(0, 8)}` } });
      await tx.order.update({ where: { id: order.id }, data: { status: 'CANCELLED', disputeResolution: `NO_SHOW_COMPENSATION:${compensation}` } });
      await tx.product.update({ where: { id: order.productId }, data: { status: 'AVAILABLE' } });
      await createNotification(tx, { userId: order.sellerId, title: 'Kompensasi dispute cair', body: `Kompensasi ${compensation.toLocaleString('id-ID')} masuk ke saldo seller.`, metadata: { orderId: order.id } });
      await createNotification(tx, { userId: order.buyerId, title: 'Dispute selesai', body: `Sisa dana ${buyerRefund.toLocaleString('id-ID')} dikembalikan ke saldo buyer.`, metadata: { orderId: order.id } });
      return { status: 'CANCELLED', compensationIdr: compensation, refundedIdr: buyerRefund };
    });
    return sendSuccess(res, { orderId: order.id, resolution, ...settled });
  } catch (error) {
    if (error instanceof z.ZodError) return sendError(res, 400, 'VALIDATION_ERROR', 'Resolusi tidak valid.');
    if (error.code === 'P2025') return sendError(res, 404, 'ORDER_NOT_FOUND', 'Order tidak ditemukan.');
    console.error('POST /admin/orders/:id/resolve error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyelesaikan sengketa.');
  }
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
        buyerRiskFlag: true,
        createdAt: true,
      },
    });

    const riskRows = users.length === 0
      ? []
      : await prisma.order.groupBy({
          by: ['buyerId'],
          where: {
            buyerId: { in: users.map((user) => user.id) },
            buyerNoShow: true,
            disputedAt: { gte: riskWindowStart() },
          },
          _count: { _all: true },
          _max: { disputedAt: true },
        });
    const riskByUser = new Map(riskRows.map((row) => [row.buyerId, row]));

    return sendSuccess(res, {
      users: users.map((user) => {
        const risk = riskByUser.get(user.id);
        const noShowCount = risk?._count?._all ?? 0;
        return {
          ...user,
          walletBalance: Number(user.walletBalance),
          buyerRisk: {
            windowDays: RISK_WINDOW_DAYS,
            noShowCount,
            lastNoShowAt: risk?._max?.disputedAt ?? null,
            active: noShowCount > 0,
          },
        };
      }),
    });
  } catch (error) {
    console.error('GET /admin/users error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar pengguna.');
  }
});

// PATCH /api/admin/users/:id
router.patch('/users/:id', validateBody(updateUserSchema), async (req, res) => {
  try {
    const { role, isKycVerified, isAuctionBlacklisted, auctionBlacklistReason, buyerRiskFlag } = req.body;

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
        ...(buyerRiskFlag !== undefined ? { buyerRiskFlag } : {}),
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
        buyerRiskFlag: true,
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
        buyerNoShow: order.buyerNoShow,
      })),
    });
  } catch (error) {
    console.error('GET /admin/orders/disputes error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar sengketa.');
  }
});

module.exports = router;
