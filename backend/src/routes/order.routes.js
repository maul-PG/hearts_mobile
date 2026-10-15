const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError, ApiError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { calculateBlockHash } = require('../utils/blockchain.util');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();

const checkoutSchema = z.object({
  productId: z.string().uuid('Format productId tidak valid'),
  voucherCode: z.string().optional(),
  currencyUsed: z.string().optional(),
});

// 14. GET /api/orders/my-orders
router.get('/my-orders', requireAuth, async (req, res) => {
  try {
    const { role } = req.query;

    const where = {};
    if (role === 'seller') {
      where.sellerId = req.user.id;
    } else {
      where.buyerId = req.user.id;
    }

    const orders = await prisma.order.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      include: {
        product: true,
        buyer: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
        seller: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
      },
    });

    const formatted = orders.map((o) => ({
      id: o.id,
      status: o.status,
      amountIdr: Number(o.amountIdr),
      discountIdr: Number(o.discountIdr),
      netPaidIdr: Number(o.netPaidIdr),
      currencyUsed: o.currencyUsed,
      createdAt: o.createdAt,
      completedAt: o.completedAt,
      product: {
        ...o.product,
        priceIdr: Number(o.product.priceIdr),
      },
      buyer: o.buyer,
      seller: o.seller,
    }));

    return sendSuccess(res, { orders: formatted });
  } catch (error) {
    console.error('GET /orders/my-orders error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat daftar pesanan.');
  }
});

// 15. POST /api/orders/checkout
router.post('/checkout', requireAuth, validateBody(checkoutSchema), async (req, res) => {
  try {
    const { productId, voucherCode, currencyUsed } = req.body;

    const result = await prisma.$transaction(async (tx) => {
      // 1. Check product existence
      const product = await tx.product.findUnique({
        where: { id: productId },
      });

      if (!product) {
        throw new ApiError(404, 'PRODUCT_NOT_FOUND', 'Barang tidak ditemukan.');
      }

      if (product.sellerId === req.user.id) {
        throw new ApiError(400, 'CANNOT_BUY_OWN_PRODUCT', 'Penjual dilarang membeli barang dagangannya sendiri.');
      }

      if (product.isTimedDrop && product.dropTimeUtc && new Date() < new Date(product.dropTimeUtc)) {
        throw new ApiError(400, 'DROP_NOT_STARTED', 'Exclusive Timed Drop belum dimulai.');
      }

      // 2. Atomic lock to prevent race conditions
      const lockResult = await tx.product.updateMany({
        where: { id: productId, status: 'AVAILABLE' },
        data: { status: 'IN_ESCROW' },
      });

      if (lockResult.count !== 1) {
        throw new ApiError(409, 'PRODUCT_UNAVAILABLE', 'Barang sudah dibeli atau sedang dalam proses checkout pengguna lain.');
      }

      // 3. Process voucher if supplied
      let discountIdr = 0;
      let appliedRewardId = null;

      if (voucherCode && voucherCode.trim() !== '') {
        const reward = await tx.gameReward.findFirst({
          where: {
            voucherCode: voucherCode.trim(),
            userId: req.user.id,
            isClaimed: false,
          },
        });

        if (!reward) {
          throw new ApiError(400, 'INVALID_VOUCHER', 'Kode voucher tidak valid atau sudah digunakan.');
        }

        discountIdr = Math.min(Number(reward.discountAmount), Number(product.priceIdr) * 0.25);
        appliedRewardId = reward.id;

        await tx.gameReward.update({
          where: { id: reward.id },
          data: { isClaimed: true },
        });
      }

      // 4. Balance check
      const amountIdr = Number(product.priceIdr);
      const netPaidIdr = amountIdr - discountIdr;

      const buyer = await tx.user.findUnique({
        where: { id: req.user.id },
      });

      if (Number(buyer.walletBalance) < netPaidIdr) {
        throw new ApiError(400, 'INSUFFICIENT_BALANCE', 'Saldo Hearts Pay tidak mencukupi untuk checkout pesanan ini.');
      }

      // 5. Debit buyer wallet & record ESCROW_HOLD
      const newBalance = Number(buyer.walletBalance) - netPaidIdr;
      await tx.user.update({
        where: { id: req.user.id },
        data: { walletBalance: newBalance },
      });

      const order = await tx.order.create({
        data: {
          productId: product.id,
          buyerId: req.user.id,
          sellerId: product.sellerId,
          gameRewardId: appliedRewardId,
          amountIdr,
          discountIdr,
          netPaidIdr,
          currencyUsed: currencyUsed || 'IDR',
          status: 'PAID_IN_ESCROW',
        },
      });

      await tx.walletTransaction.create({
        data: {
          userId: req.user.id,
          orderId: order.id,
          type: 'ESCROW_HOLD',
          amountIdr: -netPaidIdr,
          balanceAfter: newBalance,
          description: `Escrow hold pembayaran pesanan #${order.id.slice(0, 8)}`,
        },
      });

      return {
        order: {
          id: order.id,
          status: order.status,
          amountIdr: Number(order.amountIdr),
          discountIdr: Number(order.discountIdr),
          netPaidIdr: Number(order.netPaidIdr),
        },
        walletBalance: newBalance,
      };
    });

    return sendSuccess(res, result, 201);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /orders/checkout error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses checkout pesanan.');
  }
});

// 16. POST /api/orders/:id/complete
router.post('/:id/complete', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;

    const result = await prisma.$transaction(async (tx) => {
      const order = await tx.order.findUnique({
        where: { id },
      });

      if (!order) {
        throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
      }

      if (order.buyerId !== req.user.id) {
        throw new ApiError(403, 'FORBIDDEN_NOT_BUYER', 'Hanya pembeli yang berhak mengonfirmasi penerimaan barang.');
      }

      if (order.status !== 'PAID_IN_ESCROW') {
        throw new ApiError(409, 'INVALID_ORDER_STATUS', 'Status pesanan tidak valid untuk diselesaikan.');
      }

      const completedAt = new Date();

      // Update Order & Product
      await tx.order.update({
        where: { id: order.id },
        data: { status: 'COMPLETED', completedAt },
      });

      await tx.product.update({
        where: { id: order.productId },
        data: { status: 'SOLD' },
      });

      // Release Escrow to Seller
      const seller = await tx.user.findUnique({
        where: { id: order.sellerId },
      });

      const sellerNewBalance = Number(seller.walletBalance) + Number(order.amountIdr);

      await tx.user.update({
        where: { id: order.sellerId },
        data: { walletBalance: sellerNewBalance },
      });

      await tx.walletTransaction.create({
        data: {
          userId: order.sellerId,
          orderId: order.id,
          type: 'ESCROW_RELEASE',
          amountIdr: Number(order.amountIdr),
          balanceAfter: sellerNewBalance,
          description: `Pencairan dana penjualan pesanan #${order.id.slice(0, 8)}`,
        },
      });

      // Append Ownership Block in BlockchainLedger
      const lastBlock = await tx.blockchainLedger.findFirst({
        where: { productId: order.productId },
        orderBy: { blockIndex: 'desc' },
      });

      const product = await tx.product.findUnique({
        where: { id: order.productId },
      });

      const now = new Date();
      const newBlockIndex = (lastBlock ? lastBlock.blockIndex : 0) + 1;
      const prevHash = lastBlock ? lastBlock.currentHash : '0'.repeat(64);

      const blockHash = calculateBlockHash({
        blockIndex: newBlockIndex,
        timestampIso: now.toISOString(),
        productId: order.productId,
        sellerId: order.sellerId,
        buyerId: order.buyerId,
        priceIdr: Number(order.amountIdr),
        conditionSnapshot: product.conditionRating,
        previousHash: prevHash,
      });

      const newBlock = await tx.blockchainLedger.create({
        data: {
          productId: order.productId,
          blockIndex: newBlockIndex,
          timestamp: now,
          sellerId: order.sellerId,
          buyerId: order.buyerId,
          priceIdr: Number(order.amountIdr),
          conditionSnapshot: product.conditionRating,
          previousHash: prevHash,
          currentHash: blockHash,
        },
      });

      return {
        order: {
          id: order.id,
          status: 'COMPLETED',
        },
        newBlock: {
          blockIndex: newBlock.blockIndex,
          previousHash: newBlock.previousHash,
          currentHash: newBlock.currentHash,
          timestamp: newBlock.timestamp,
        },
      };
    });

    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /orders/:id/complete error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyelesaikan pesanan.');
  }
});

// 17. POST /api/orders/:id/cancel
router.post('/:id/cancel', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;

    const result = await prisma.$transaction(async (tx) => {
      const order = await tx.order.findUnique({
        where: { id },
      });

      if (!order) {
        throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
      }

      if (order.buyerId !== req.user.id && order.sellerId !== req.user.id) {
        throw new ApiError(403, 'FORBIDDEN', 'Hanya pembeli atau penjual yang berhak membatalkan pesanan.');
      }

      if (order.status !== 'PAID_IN_ESCROW') {
        throw new ApiError(409, 'INVALID_ORDER_STATUS', 'Hanya pesanan berstatus PAID_IN_ESCROW yang dapat dibatalkan.');
      }

      // Update Order & Product
      await tx.order.update({
        where: { id: order.id },
        data: { status: 'CANCELLED' },
      });

      await tx.product.update({
        where: { id: order.productId },
        data: { status: 'AVAILABLE' },
      });

      // Refund Buyer
      const buyer = await tx.user.findUnique({
        where: { id: order.buyerId },
      });

      const refundAmount = Number(order.netPaidIdr);
      const buyerNewBalance = Number(buyer.walletBalance) + refundAmount;

      await tx.user.update({
        where: { id: order.buyerId },
        data: { walletBalance: buyerNewBalance },
      });

      await tx.walletTransaction.create({
        data: {
          userId: order.buyerId,
          orderId: order.id,
          type: 'ESCROW_REFUND',
          amountIdr: refundAmount,
          balanceAfter: buyerNewBalance,
          description: `Pengembalian dana pembatalan pesanan #${order.id.slice(0, 8)}`,
        },
      });

      // Restore voucher if applied
      if (order.gameRewardId) {
        await tx.gameReward.update({
          where: { id: order.gameRewardId },
          data: { isClaimed: false },
        });
      }

      return {
        order: {
          id: order.id,
          status: 'CANCELLED',
        },
        refundedAmountIdr: refundAmount,
        walletBalance: buyerNewBalance,
      };
    });

    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /orders/:id/cancel error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal membatalkan pesanan.');
  }
});

module.exports = router;
