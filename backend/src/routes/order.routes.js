const express = require('express');
const crypto = require('crypto');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError, ApiError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { calculateBlockHash } = require('../utils/blockchain.util');
const { validateBody } = require('../middlewares/validate.middleware');
const { upload } = require('../middlewares/upload.middleware');
const { assertProductNotAuctionLocked } = require('../services/auction.service');
const { assertOrderTransition } = require('../utils/orderTransition.util');
const { createNotification } = require('../utils/notification.util');

const router = express.Router();

const checkoutSchema = z.object({
  productId: z.string().uuid('Format productId tidak valid'),
  voucherCode: z.string().optional(),
  currencyUsed: z.string().optional(),
  shippingAddressId: z.string().uuid('Format shippingAddressId tidak valid').optional(),
  courierName: z.string().optional(),
  shippingCostIdr: z.number().min(0, 'Ongkir tidak boleh negatif').optional().default(0),
  offerId: z.string().uuid('Format offerId tidak valid').optional(),
  fulfillmentMethod: z.enum(['DELIVERY', 'COD']).optional().default('DELIVERY'),
  codSpotId: z.string().uuid('Format codSpotId tidak valid').optional(),
});

const shipSchema = z.object({
  trackingNumber: z.string().min(3, 'Nomor resi pengiriman kurir minimal 3 karakter'),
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
        shippingAddress: true,
        codSpot: true,
        review: true,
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
      fulfillmentMethod: o.fulfillmentMethod,
      codPaymentToken: o.sellerId === req.user.id ? o.codPaymentToken : null,
      codDeadlineAt: o.codDeadlineAt,
      codMeetupAt: o.codMeetupAt,
      codMeetupStatus: o.codMeetupStatus,
      onlineDeadlineAt: o.onlineDeadlineAt,
      deliveredAt: o.deliveredAt,
      sellerAcceptedAt: o.sellerAcceptedAt,
      trackingEvents: o.trackingEvents,
      codProofUrl: o.codProofUrl,
      serviceFeeIdr: Number(o.serviceFeeIdr || 0),
      codSpot: o.codSpot,
      amountIdr: Number(o.amountIdr),
      discountIdr: Number(o.discountIdr),
      shippingCostIdr: Number(o.shippingCostIdr || 0),
      netPaidIdr: Number(o.netPaidIdr),
      courierName: o.courierName,
      trackingNumber: o.trackingNumber,
      packingProofUrl: o.packingProofUrl,
      disputeReason: o.disputeReason,
      disputedAt: o.disputedAt,
      disputeResolution: o.disputeResolution,
      bundleId: o.bundleId,
      bundleDiscountIdr: Number(o.bundleDiscountIdr || 0),
      review: o.review ? {
        id: o.review.id,
        rating: o.review.rating,
        comment: o.review.comment,
        photoUrl: o.review.photoUrl,
        createdAt: o.review.createdAt,
      } : null,
      currencyUsed: o.currencyUsed,
      createdAt: o.createdAt,
      shippedAt: o.shippedAt,
      completedAt: o.completedAt,
      shippingAddress: o.shippingAddress,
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
    const { productId, voucherCode, currencyUsed, shippingAddressId, courierName, shippingCostIdr, offerId, fulfillmentMethod, codSpotId } = req.body;

    const result = await prisma.$transaction(async (tx) => {
      // 1. Check product existence
      const product = await tx.product.findUnique({
        where: { id: productId },
      });

      if (!product) {
        throw new ApiError(404, 'PRODUCT_NOT_FOUND', 'Barang tidak ditemukan.');
      }

      await assertProductNotAuctionLocked(tx, productId);

      if (fulfillmentMethod === 'COD' && (!codSpotId || product.isTimedDrop)) {
        throw new ApiError(400, 'INVALID_COD_PRODUCT', 'COD hanya tersedia untuk produk katalog biasa dan memerlukan Safe COD Spot.');
      }

      const codSpot = fulfillmentMethod === 'COD'
        ? await tx.safeCodSpot.findFirst({ where: { id: codSpotId, isActive: true } })
        : null;
      if (fulfillmentMethod === 'COD' && !codSpot) {
        throw new ApiError(400, 'INVALID_COD_SPOT', 'Safe COD Spot tidak aktif atau tidak ditemukan.');
      }

      if (product.sellerId === req.user.id) {
        throw new ApiError(403, 'CANNOT_BUY_OWN_PRODUCT', 'Penjual dilarang membeli barang dagangannya sendiri.');
      }

      if (product.isTimedDrop && product.dropTimeUtc && new Date() < new Date(product.dropTimeUtc)) {
        throw new ApiError(400, 'DROP_NOT_STARTED', 'Exclusive Timed Drop belum dimulai.');
      }

      // Check Seller Vacation Mode (FR-60)
      const sellerUser = await tx.user.findUnique({
        where: { id: product.sellerId },
      });
      if (sellerUser && sellerUser.isVacationMode) {
        throw new ApiError(400, 'SELLER_ON_VACATION', 'Penjual sedang dalam Mode Libur Toko dan tidak dapat menerima pesanan saat ini.');
      }

      // 2. Atomic lock to prevent race conditions
      const lockResult = await tx.product.updateMany({
        where: { id: productId, status: 'AVAILABLE' },
        data: { status: 'IN_ESCROW' },
      });

      if (lockResult.count !== 1) {
        throw new ApiError(409, 'PRODUCT_UNAVAILABLE', 'Barang sudah dibeli atau sedang dalam proses checkout pengguna lain.');
      }

      // 3. Process negotiated offer if supplied (FR-47)
      let negotiatedDiscountIdr = 0;
      if (offerId) {
        const offer = await tx.chatMessage.findUnique({
          where: { id: offerId },
          include: { conversation: true },
        });

        if (
          !offer ||
          offer.messageType !== 'OFFER' ||
          offer.offerStatus !== 'ACCEPTED' ||
          offer.conversation.productId !== productId ||
          offer.conversation.buyerId !== req.user.id
        ) {
          throw new ApiError(400, 'INVALID_OFFER', 'Tawaran harga yang dipilih tidak valid atau belum disetujui penjual.');
        }

        const agreedPrice = Number(offer.offerPriceIdr);
        const origPrice = Number(product.priceIdr);
        if (agreedPrice < origPrice) {
          negotiatedDiscountIdr = origPrice - agreedPrice;
        }
      }

      // 4. Process voucher if supplied
      let voucherDiscountIdr = 0;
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

        const baseForVoucher = Number(product.priceIdr) - negotiatedDiscountIdr;
        voucherDiscountIdr = Math.min(Number(reward.discountAmount), baseForVoucher * 0.25);
        appliedRewardId = reward.id;

        await tx.gameReward.update({
          where: { id: reward.id },
          data: { isClaimed: true },
        });
      }

      const totalDiscountIdr = negotiatedDiscountIdr + voucherDiscountIdr;

      // 5. Balance check (including shipping cost)
      const amountIdr = Number(product.priceIdr);
      // COD happens at a Safe COD Spot: no courier shipping is charged, only the COD service fee.
      const shippingCost = fulfillmentMethod === 'COD' ? 0 : Number(shippingCostIdr || 0);
      const serviceFee = fulfillmentMethod === 'COD' ? 5000 : 0;
      const netPaidIdr = Math.max(0, amountIdr - totalDiscountIdr) + shippingCost + serviceFee;

      const buyer = await tx.user.findUnique({
        where: { id: req.user.id },
      });

      if (Number(buyer.walletBalance) < netPaidIdr) {
        throw new ApiError(400, 'INSUFFICIENT_BALANCE', 'Saldo Hearts Pay tidak mencukupi untuk checkout pesanan ini.');
      }

      // 6. Debit buyer wallet & record ESCROW_HOLD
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
          shippingAddressId: fulfillmentMethod === 'COD' ? null : (shippingAddressId || null),
          courierName: fulfillmentMethod === 'COD' ? 'Safe COD' : (courierName || 'Reguler Kurir'),
          shippingCostIdr: shippingCost,
          serviceFeeIdr: serviceFee,
          fulfillmentMethod,
          codSpotId: codSpot?.id || null,
          codPaymentToken: fulfillmentMethod === 'COD' ? crypto.randomBytes(24).toString('hex') : null,
          codDeadlineAt: fulfillmentMethod === 'COD' ? new Date(Date.now() + 3 * 24 * 60 * 60 * 1000) : null,
          onlineDeadlineAt: fulfillmentMethod === 'DELIVERY' ? new Date(Date.now() + 3 * 24 * 60 * 60 * 1000) : null,
          amountIdr,
          discountIdr: totalDiscountIdr,
          netPaidIdr,
          currencyUsed: currencyUsed || 'IDR',
          status: 'PAID_IN_ESCROW',
        },
      });

      const shippingLabel = fulfillmentMethod === 'COD'
        ? ' + Biaya layanan COD Rp5.000'
        : shippingCost > 0
          ? ` + Ongkir Rp${shippingCost.toLocaleString('id-ID')}`
          : ' (Gratis Ongkir)';
      await tx.walletTransaction.create({
        data: {
          userId: req.user.id,
          orderId: order.id,
          type: 'ESCROW_HOLD',
          amountIdr: -netPaidIdr,
          balanceAfter: newBalance,
          description: `Escrow hold pembayaran pesanan #${order.id.slice(0, 8)}${shippingLabel}`,
        },
      });

      if (fulfillmentMethod === 'COD') {
        const conversation = await tx.chatConversation.upsert({
          where: { buyerId_sellerId_productId: { buyerId: req.user.id, sellerId: product.sellerId, productId: product.id } },
          create: { buyerId: req.user.id, sellerId: product.sellerId, productId: product.id },
          update: {},
        });
        const content = `SYSTEM • COD ${order.id.slice(0, 8)}: dana ditahan. Lokasi awal: ${codSpot.name}. Sepakati waktu temu lewat chat. Batas transaksi 3 hari sejak checkout.`;
        await tx.chatMessage.create({
          data: { conversationId: conversation.id, senderId: req.user.id, messageType: 'SYSTEM', content },
        });
        await tx.chatConversation.update({ where: { id: conversation.id }, data: { lastMessage: content, lastSenderId: req.user.id } });
      }
      await createNotification(tx, { userId: product.sellerId, title: fulfillmentMethod === 'COD' ? 'Pesanan COD baru' : 'Pesanan baru masuk', body: `Pesanan "${product.title}" menunggu tindakan seller.`, metadata: { orderId: order.id } });

      return {
        order: {
          id: order.id,
          status: order.status,
          amountIdr: Number(order.amountIdr),
          discountIdr: Number(order.discountIdr),
          shippingCostIdr: Number(order.shippingCostIdr),
          netPaidIdr: Number(order.netPaidIdr),
          courierName: order.courierName,
          fulfillmentMethod: order.fulfillmentMethod,
          codSpot,
          codPaymentToken: order.codPaymentToken,
          codDeadlineAt: order.codDeadlineAt,
          serviceFeeIdr: Number(order.serviceFeeIdr),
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

// 16. POST /api/orders/:id/ship (FR-50 & FR-59: Seller ships with tracking number & mandatory packing proof)
router.post('/:id/ship', requireAuth, upload.single('packingProof'), async (req, res) => {
  try {
    const { id } = req.params;
    const trackingNumber = (req.body.trackingNumber || '').trim();
    const packingProofUrl = req.file
      ? (req.file.secure_url || req.file.path)
      : (req.body.packingProofUrl || '').trim();

    if (!trackingNumber || trackingNumber.length < 3) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Nomor resi pengiriman kurir minimal 3 karakter.');
    }

    if (!packingProofUrl) {
      return sendError(res, 400, 'PACKING_PROOF_REQUIRED', 'Wajib mengunggah 1 foto bukti paket rapi berlabel resi sebelum nomor resi dapat diinput.');
    }

    const result = await prisma.$transaction(async (tx) => {
      const order = await tx.order.findUnique({
        where: { id },
      });

      if (!order) {
        throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
      }

      if (order.sellerId !== req.user.id) {
        throw new ApiError(403, 'FORBIDDEN_NOT_SELLER', 'Hanya penjual yang berhak memperbarui nomor resi pengiriman.');
      }

    if (order.status !== 'PAID_IN_ESCROW' || order.fulfillmentMethod === 'COD') {
        throw new ApiError(409, 'INVALID_ORDER_STATUS', 'Hanya pesanan berstatus PAID_IN_ESCROW yang dapat dikirim.');
      }

      const shippedAt = new Date();
      if (order.onlineDeadlineAt && order.onlineDeadlineAt < shippedAt) {
        throw new ApiError(409, 'SHIP_WINDOW_EXPIRED', 'Batas pengiriman 3 hari telah lewat. Pesanan menunggu refund otomatis.');
      }
      if (order.fulfillmentMethod !== 'DELIVERY' || !order.sellerAcceptedAt) {
        throw new ApiError(409, 'ORDER_NOT_ACCEPTED', 'Seller harus menerima pesanan sebelum mengirim.');
      }
      assertOrderTransition(order.status, 'SHIPPED');
      const priorEvents = Array.isArray(order.trackingEvents) ? order.trackingEvents : [];
      const trackingEvents = [
        ...priorEvents,
        { status: 'PICKED_UP', location: 'Titik pickup seller', occurredAt: shippedAt.toISOString() },
      ];
      const updatedOrder = await tx.order.update({
        where: { id },
        data: {
          status: 'SHIPPED',
          trackingNumber: trackingNumber.trim(),
          packingProofUrl,
          shippedAt,
          trackingEvents,
        },
      });

      await createNotification(tx, {
        userId: order.buyerId,
        title: 'Pesanan dikirim',
        body: `Seller mengirim pesanan dengan resi ${updatedOrder.trackingNumber}. Lacak status pengiriman di detail pesanan.`,
        metadata: { orderId: order.id, trackingNumber: updatedOrder.trackingNumber },
      });

      return {
        order: {
          id: updatedOrder.id,
          status: updatedOrder.status,
          trackingNumber: updatedOrder.trackingNumber,
          packingProofUrl: updatedOrder.packingProofUrl,
          shippedAt: updatedOrder.shippedAt,
        },
        message: `Nomor resi ${updatedOrder.trackingNumber} berhasil diinput beserta bukti pengepakan. Status pesanan diperbarui menjadi SHIPPED.`,
      };
    });

    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /orders/:id/ship error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses pengiriman pesanan.');
  }
});

router.post('/:id/accept', requireAuth, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    if (order.sellerId !== req.user.id || order.fulfillmentMethod !== 'DELIVERY' || order.status !== 'PAID_IN_ESCROW') {
      throw new ApiError(409, 'INVALID_ORDER_STATUS', 'Hanya seller dapat menerima pesanan pengiriman yang masih menunggu.');
    }
    if (order.onlineDeadlineAt && order.onlineDeadlineAt < new Date()) throw new ApiError(409, 'ORDER_ACCEPTANCE_EXPIRED', 'Batas konfirmasi order telah lewat. Refund otomatis sedang diproses.');
    const updated = await prisma.order.update({ where: { id: order.id }, data: { sellerAcceptedAt: new Date() } });
    await createNotification(prisma, { userId: order.buyerId, title: 'Seller menerima pesanan', body: 'Seller akan menyiapkan dan mengirim pesanan dalam 3 hari.', metadata: { orderId: order.id } });
    return sendSuccess(res, { order: { id: updated.id, status: updated.status, sellerAcceptedAt: updated.sellerAcceptedAt, onlineDeadlineAt: updated.onlineDeadlineAt } });
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/accept error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menerima pesanan.');
  }
});

router.post('/:id/delivered-proof', requireAuth, upload.single('proof'), async (req, res) => {
  try {
    const proofUrl = req.file?.secure_url || req.file?.path;
    if (!proofUrl) return sendError(res, 400, 'DELIVERY_PROOF_REQUIRED', 'Foto bukti barang diterima wajib diambil dari kamera.');
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    if (order.buyerId !== req.user.id || order.fulfillmentMethod !== 'DELIVERY' || order.status !== 'SHIPPED') throw new ApiError(409, 'INVALID_ORDER_STATUS', 'Bukti penerimaan hanya berlaku untuk buyer pada pesanan SHIPPED.');
    assertOrderTransition(order.status, 'DELIVERED_PENDING_CONFIRMATION');
    const updated = await prisma.order.update({ where: { id: order.id }, data: { status: 'DELIVERED_PENDING_CONFIRMATION', deliveredAt: new Date(), codProofUrl: proofUrl } });
    await createNotification(prisma, { userId: order.sellerId, title: 'Bukti penerimaan diterima', body: 'Buyer mengunggah bukti penerimaan. Masa komplain 48 jam dimulai.', metadata: { orderId: order.id } });
    return sendSuccess(res, { order: { id: updated.id, status: updated.status, deliveredAt: updated.deliveredAt, proofUrl } });
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/delivered-proof error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyimpan bukti penerimaan.');
  }
});

router.post('/:id/cod/scan', requireAuth, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id }, include: { codSpot: true } });
    if (!order) throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    if (order.buyerId !== req.user.id) throw new ApiError(403, 'FORBIDDEN_NOT_BUYER', 'Hanya pembeli dapat memindai QR pembayaran ini.');
    if (order.fulfillmentMethod !== 'COD' || order.status !== 'PAID_IN_ESCROW') throw new ApiError(409, 'INVALID_COD_STATUS', 'QR COD tidak aktif untuk pesanan ini.');
    if (order.codDeadlineAt && order.codDeadlineAt < new Date()) throw new ApiError(409, 'COD_EXPIRED', 'Batas waktu COD telah berakhir.');
    if (req.body.token !== order.codPaymentToken) throw new ApiError(400, 'INVALID_COD_QR', 'QR pembayaran tidak valid.');
    if (!order.codQrDisplayedAt) throw new ApiError(409, 'COD_QR_NOT_DISPLAYED', 'Penjual belum menampilkan QR pembayaran.');
    if (Date.now() - order.codQrDisplayedAt.getTime() > 5 * 60 * 1000) throw new ApiError(409, 'COD_QR_EXPIRED', 'QR kedaluwarsa. Minta seller menampilkan QR baru.');
    if (order.codPaymentToken !== req.body.token) throw new ApiError(409, 'COD_QR_ROTATED', 'Seller menampilkan QR baru. Muat ulang QR dan pindai ulang.');

    const updated = await prisma.$transaction(async (tx) => {
      assertOrderTransition(order.status, 'COD_PAID');
      const claimed = await tx.order.updateMany({
        where: { id: order.id, status: 'PAID_IN_ESCROW', codPaymentToken: req.body.token },
        data: { status: 'COD_PAID', codPaymentToken: null, codQrDisplayedAt: null },
      });
      if (claimed.count !== 1) throw new ApiError(409, 'COD_QR_ALREADY_USED', 'QR pembayaran sudah digunakan.');
      return { heldAmountIdr: Number(order.netPaidIdr) };
    });
    await createNotification(prisma, {
      userId: order.sellerId,
      title: 'Pembayaran COD diterima',
      body: `Buyer memindai QR untuk order #${order.id.slice(0, 8)}. Lanjutkan serah terima dan unggah bukti COD.`,
      metadata: { orderId: order.id },
    });
    return sendSuccess(res, { order: { id: order.id, status: 'COD_PAID' }, amountIdr: Number(order.netPaidIdr), heldAmountIdr: updated.heldAmountIdr });
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/scan error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memvalidasi QR pembayaran.');
  }
});

router.post('/:id/cod/confirm-payment', requireAuth, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    if (order.sellerId !== req.user.id || order.status !== 'PAID_IN_ESCROW' || order.fulfillmentMethod !== 'COD' || !order.codPaymentToken || order.codMeetupStatus !== 'ACCEPTED') {
      throw new ApiError(409, 'INVALID_COD_STATUS', 'QR COD tidak aktif, bukan milik penjual ini, atau titik dan waktu temu belum disetujui.');
    }
    const updated = await prisma.order.update({ where: { id: order.id }, data: { codPaymentToken: crypto.randomBytes(24).toString('hex'), codQrDisplayedAt: new Date() } });
    await createNotification(prisma, {
      userId: order.buyerId,
      title: 'QR COD siap dipindai',
      body: `Seller menampilkan QR pembayaran untuk order #${order.id.slice(0, 8)}. QR berlaku 5 menit.`,
      metadata: { orderId: order.id },
    });
    return sendSuccess(res, { orderId: updated.id, paymentToken: updated.codPaymentToken, amountIdr: Number(updated.netPaidIdr), expiresAt: updated.codDeadlineAt, mode: 'IN_APP_DEMO' });
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/confirm-payment error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menampilkan QR COD.');
  }
});

router.post('/:id/cod/qr-scan', requireAuth, async (req, res) => {
  try {
    const schema = z.object({ token: z.string().length(48) });
    const { token } = schema.parse(req.body);
    const order = await prisma.order.findFirst({ where: { codPaymentToken: token, fulfillmentMethod: 'COD', status: 'PAID_IN_ESCROW' } });
    if (!order) throw new ApiError(404, 'INVALID_COD_QR', 'QR tidak aktif, kedaluwarsa, atau sudah digunakan.');
    if (order.buyerId !== req.user.id) throw new ApiError(403, 'FORBIDDEN_NOT_BUYER', 'QR pembayaran hanya dapat digunakan buyer order ini.');
    if (order.codMeetupStatus !== 'ACCEPTED') throw new ApiError(409, 'COD_MEETUP_NOT_ACCEPTED', 'Titik dan waktu Safe COD belum disetujui kedua pihak.');
    if (!order.codQrDisplayedAt || Date.now() - order.codQrDisplayedAt.getTime() > 5 * 60 * 1000) throw new ApiError(409, 'COD_QR_EXPIRED', 'QR kedaluwarsa. Minta seller menampilkan QR baru.');
    assertOrderTransition(order.status, 'COD_PAID');
    const changed = await prisma.order.updateMany({ where: { id: order.id, status: 'PAID_IN_ESCROW', codPaymentToken: token }, data: { status: 'COD_PAID', codPaymentToken: null, codQrDisplayedAt: null } });
    if (changed.count !== 1) throw new ApiError(409, 'COD_QR_ALREADY_USED', 'QR sudah digunakan.');
    await createNotification(prisma, {
      userId: order.sellerId,
      title: 'Pembayaran COD diterima',
      body: `Buyer memindai QR untuk order #${order.id.slice(0, 8)}. Lanjutkan serah terima dan unggah bukti COD.`,
      metadata: { orderId: order.id },
    });
    return sendSuccess(res, { orderId: order.id, status: 'COD_PAID', amountIdr: Number(order.netPaidIdr) });
  } catch (error) {
    if (error instanceof z.ZodError) return sendError(res, 400, 'VALIDATION_ERROR', 'Token QR tidak valid.');
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/qr-scan error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses pembayaran COD.');
  }
});

router.post('/:id/cod/proof', requireAuth, upload.single('proof'), async (req, res) => {
  try {
    const proofUrl = req.file?.secure_url || req.file?.path;
    if (!proofUrl) return sendError(res, 400, 'COD_PROOF_REQUIRED', 'Foto bukti COD wajib diambil dan diunggah dari kamera aplikasi.');
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    if (order.buyerId !== req.user.id) throw new ApiError(403, 'FORBIDDEN_NOT_BUYER', 'Hanya pembeli dapat mengunggah bukti COD.');
    if (order.fulfillmentMethod !== 'COD' || order.status !== 'COD_PAID') throw new ApiError(409, 'INVALID_COD_STATUS', 'Pembayaran COD belum terverifikasi.');
    if (order.codMeetupStatus !== 'ACCEPTED' || !order.codSpotId) throw new ApiError(409, 'COD_MEETUP_NOT_ACCEPTED', 'Titik dan waktu Safe COD belum disetujui kedua pihak.');
    assertOrderTransition(order.status, 'COD_PROOF_UPLOADED');
    const updated = await prisma.order.update({ where: { id: order.id }, data: { status: 'COD_PROOF_UPLOADED', codProofUrl: proofUrl } });
    await createNotification(prisma, {
      userId: order.sellerId,
      title: 'Bukti COD diunggah',
      body: `Buyer mengunggah bukti serah terima order #${order.id.slice(0, 8)}. Konfirmasi untuk mencairkan dana.`,
      metadata: { orderId: order.id },
    });
    return sendSuccess(res, { order: { id: updated.id, status: updated.status, codProofUrl: updated.codProofUrl } });
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/proof error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyimpan bukti COD.');
  }
});

router.post('/:id/cod/confirm', requireAuth, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    if (order.sellerId !== req.user.id && req.user.role !== 'ADMIN') throw new ApiError(403, 'FORBIDDEN', 'Konfirmasi hanya dapat dilakukan penjual atau admin.');
    if (order.fulfillmentMethod !== 'COD' || order.status !== 'COD_PROOF_UPLOADED') throw new ApiError(409, 'INVALID_COD_STATUS', 'Bukti COD belum tersedia untuk dikonfirmasi.');
    if (req.user.role !== 'ADMIN' && order.codMeetupStatus !== 'ACCEPTED') throw new ApiError(409, 'COD_MEETUP_NOT_ACCEPTED', 'Titik dan waktu Safe COD belum disetujui kedua pihak.');
    assertOrderTransition(order.status, 'COMPLETED');
    const result = await prisma.$transaction(async (tx) => {
      await tx.order.update({ where: { id: order.id }, data: { status: 'COMPLETED', completedAt: new Date() } });
      await tx.product.update({ where: { id: order.productId }, data: { status: 'SOLD' } });
      const seller = await tx.user.findUnique({ where: { id: order.sellerId } });
      const balance = Number(seller.walletBalance) + Number(order.netPaidIdr);
      await tx.user.update({ where: { id: order.sellerId }, data: { walletBalance: balance } });
      await tx.walletTransaction.create({ data: { userId: order.sellerId, orderId: order.id, type: 'ESCROW_RELEASE', amountIdr: Number(order.netPaidIdr), balanceAfter: balance, description: `Pencairan COD pesanan #${order.id.slice(0, 8)}` } });
      await createNotification(tx, {
        userId: order.buyerId,
        title: 'COD selesai',
        body: `Transaksi COD order #${order.id.slice(0, 8)} selesai. Dana diteruskan ke seller.`,
        metadata: { orderId: order.id },
      });
      return { order: { id: order.id, status: 'COMPLETED' }, walletBalance: balance };
    });
    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/confirm error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyelesaikan COD.');
  }
});

router.post('/:id/cod/report-no-show', requireAuth, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order) throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    if (order.sellerId !== req.user.id || order.fulfillmentMethod !== 'COD' || !['PAID_IN_ESCROW', 'COD_PAID'].includes(order.status)) {
      throw new ApiError(409, 'INVALID_NO_SHOW_REPORT', 'Laporan tidak dapat diajukan untuk pesanan ini.');
    }
    const updated = await prisma.$transaction(async (tx) => {
      await tx.user.update({ where: { id: order.buyerId }, data: { buyerRiskFlag: true } });
      await createNotification(tx, {
        userId: order.buyerId,
        title: 'Laporan buyer tidak hadir',
        body: `Seller melaporkan ketidakhadiran pada COD order #${order.id.slice(0, 8)}. Dana ditahan hingga admin meninjau.`,
        metadata: { orderId: order.id },
      });
      return tx.order.update({ where: { id: order.id }, data: { status: 'DISPUTED', buyerNoShow: true, disputeReason: 'Seller melaporkan buyer tidak hadir di Safe COD Spot.', disputedAt: new Date() } });
    });
    return sendSuccess(res, { order: { id: updated.id, status: updated.status, buyerNoShow: true }, message: 'Laporan diteruskan ke admin. Dana tetap ditahan hingga ditinjau.' });
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/report-no-show error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal melaporkan buyer tidak hadir.');
  }
});

router.post('/:id/cod/meetup', requireAuth, async (req, res) => {
  try {
    const schema = z.object({ codSpotId: z.string().uuid(), scheduledAt: z.coerce.date() });
    const { codSpotId, scheduledAt } = schema.parse(req.body);
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order || order.fulfillmentMethod !== 'COD' || order.status !== 'PAID_IN_ESCROW' || order.codMeetupStatus === 'ACCEPTED') throw new ApiError(409, 'INVALID_COD_STATUS', 'Jadwal COD tidak dapat diubah untuk order ini.');
    if (order.sellerId !== req.user.id) throw new ApiError(403, 'SELLER_ONLY', 'Hanya penjual yang dapat mengusulkan titik dan waktu Safe COD.');
    if (order.codDeadlineAt && scheduledAt > order.codDeadlineAt) throw new ApiError(400, 'COD_DEADLINE_EXCEEDED', 'Jadwal harus berada dalam 3 hari sejak checkout.');
    if (scheduledAt <= new Date()) throw new ApiError(400, 'INVALID_MEETUP_TIME', 'Jadwal COD harus berada di waktu mendatang.');
    const spot = await prisma.safeCodSpot.findFirst({ where: { id: codSpotId, isActive: true } });
    if (!spot) throw new ApiError(400, 'INVALID_COD_SPOT', 'Safe COD Spot tidak aktif.');
    const previousEvents = Array.isArray(order.trackingEvents) ? order.trackingEvents : [];
    const updated = await prisma.order.update({ where: { id: order.id }, data: { codSpotId, codMeetupAt: scheduledAt, codMeetupStatus: 'PROPOSED', trackingEvents: [...previousEvents, { status: 'MEETUP_PROPOSED', scheduledAt: scheduledAt.toISOString(), proposerId: req.user.id }] } });
    await createNotification(prisma, {
      userId: order.buyerId === req.user.id ? order.sellerId : order.buyerId,
      title: 'Usulan jadwal COD',
      body: `Ada usulan COD di ${spot.name}. Setujui lewat chat agar QR pembayaran dapat ditampilkan.`,
      metadata: { orderId: order.id },
    });
    const conversation = await prisma.chatConversation.findUnique({ where: { buyerId_sellerId_productId: { buyerId: order.buyerId, sellerId: order.sellerId, productId: order.productId } } });
    if (conversation) {
      const content = `SYSTEM • Usulan COD: ${spot.name}, ${scheduledAt.toISOString()}. Pembeli, setujui usulan ini lewat chat. Batas checkout tetap ${order.codDeadlineAt?.toISOString()}.`;
      await prisma.chatMessage.create({ data: { conversationId: conversation.id, senderId: req.user.id, messageType: 'SYSTEM', content } });
      await prisma.chatConversation.update({ where: { id: conversation.id }, data: { lastMessage: content, lastSenderId: req.user.id } });
    }
    return sendSuccess(res, { orderId: order.id, codSpot: spot, scheduledAt, deadlineAt: order.codDeadlineAt });
  } catch (error) {
    if (error instanceof z.ZodError) return sendError(res, 400, 'VALIDATION_ERROR', 'Lokasi dan waktu COD tidak valid.');
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/meetup error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengatur pertemuan COD.');
  }
});

router.post('/:id/cod/meetup/accept', requireAuth, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id }, include: { codSpot: true } });
    if (!order || order.fulfillmentMethod !== 'COD' || order.status !== 'PAID_IN_ESCROW' || order.codMeetupStatus !== 'PROPOSED') throw new ApiError(409, 'NO_COD_MEETUP_PROPOSAL', 'Tidak ada jadwal COD yang menunggu persetujuan.');
    if (order.buyerId !== req.user.id && order.sellerId !== req.user.id) throw new ApiError(403, 'FORBIDDEN', 'Hanya pihak transaksi yang dapat menyetujui.');
    const events = Array.isArray(order.trackingEvents) ? order.trackingEvents : [];
    const proposal = [...events].reverse().find((event) => event.status === 'MEETUP_PROPOSED');
    const proposer = proposal?.proposerId;
    if (proposer === req.user.id) throw new ApiError(403, 'CANNOT_ACCEPT_OWN_PROPOSAL', 'Pihak yang mengusulkan tidak dapat menyetujui usulnya sendiri.');
    const updated = await prisma.order.update({ where: { id: order.id }, data: { codMeetupStatus: 'ACCEPTED' } });
    const meetupLabel = updated.codMeetupAt
      ? new Date(updated.codMeetupAt).toLocaleString('id-ID', { timeZone: 'Asia/Jakarta', dateStyle: 'medium', timeStyle: 'short' })
      : '-';
    await createNotification(prisma, {
      userId: order.buyerId === req.user.id ? order.sellerId : order.buyerId,
      title: 'Jadwal COD disetujui',
      body: `Jadwal temu COD order #${order.id.slice(0, 8)} disetujui. Bertemu di ${order.codSpot?.name ?? 'Safe COD Spot'} pada ${meetupLabel}.`,
      metadata: { orderId: order.id },
    });
    const conversation = await prisma.chatConversation.findUnique({
      where: { buyerId_sellerId_productId: { buyerId: order.buyerId, sellerId: order.sellerId, productId: order.productId } },
    });
    if (conversation) {
      const content = `SYSTEM • Jadwal COD disetujui: ${order.codSpot?.name ?? 'Safe COD Spot'}, ${meetupLabel}. Pembeli dapat memindai QR pembayaran saat bertemu.`;
      await prisma.chatMessage.create({ data: { conversationId: conversation.id, senderId: req.user.id, messageType: 'SYSTEM', content } });
      await prisma.chatConversation.update({ where: { id: conversation.id }, data: { lastMessage: content, lastSenderId: req.user.id } });
    }
    return sendSuccess(res, { orderId: updated.id, meetupAt: updated.codMeetupAt, codSpot: order.codSpot, status: updated.codMeetupStatus });
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/meetup/accept error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyetujui jadwal COD.');
  }
});

router.post('/:id/cod/cancel', requireAuth, async (req, res) => {
  try {
    const order = await prisma.order.findUnique({ where: { id: req.params.id } });
    if (!order || order.fulfillmentMethod !== 'COD' || order.status !== 'PAID_IN_ESCROW') throw new ApiError(409, 'INVALID_COD_STATUS', 'COD tidak dapat dibatalkan pada status ini.');
    if (order.buyerId !== req.user.id) throw new ApiError(403, 'FORBIDDEN_NOT_BUYER', 'Hanya buyer dapat membatalkan COD sebelum QR dibayar.');
    const result = await prisma.$transaction(async (tx) => {
      const buyer = await tx.user.findUnique({ where: { id: order.buyerId } });
      const balance = Number(buyer.walletBalance) + Number(order.netPaidIdr);
      await tx.user.update({ where: { id: buyer.id }, data: { walletBalance: balance } });
      await tx.walletTransaction.create({ data: { userId: buyer.id, orderId: order.id, type: 'ESCROW_REFUND', amountIdr: Number(order.netPaidIdr), balanceAfter: balance, description: `Refund pembatalan COD #${order.id.slice(0, 8)}` } });
      await tx.order.update({ where: { id: order.id }, data: { status: 'CANCELLED', codPaymentToken: null } });
      await tx.product.update({ where: { id: order.productId }, data: { status: 'AVAILABLE' } });
      await createNotification(tx, {
        userId: order.sellerId,
        title: 'COD dibatalkan buyer',
        body: `Buyer membatalkan COD order #${order.id.slice(0, 8)}. Produk kembali tersedia.`,
        metadata: { orderId: order.id },
      });
      return { orderId: order.id, status: 'CANCELLED', refundedAmountIdr: Number(order.netPaidIdr), walletBalance: balance };
    });
    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) return sendError(res, error.statusCode, error.code, error.message);
    console.error('POST /orders/:id/cod/cancel error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal membatalkan COD.');
  }
});

// 17. POST /api/orders/:id/complete (FR-50: Buyer confirms receipt after SHIPPED)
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

      if (order.status === 'DISPUTED') {
        throw new ApiError(
          409,
          'ORDER_IN_DISPUTE',
          'Pesanan sedang dalam proses sengketa/komplain. Dana escrow dibekukan sampai tercapai resolusi damai.'
        );
      }

       if (order.status !== 'DELIVERED_PENDING_CONFIRMATION') {
        throw new ApiError(
          409,
          'INVALID_ORDER_STATUS',
          'Pesanan harus dalam status SHIPPED (sudah dikirim penjual) sebelum dapat diselesaikan oleh pembeli.'
        );
      }

      const completedAt = new Date();
      if (order.status === 'DELIVERED_PENDING_CONFIRMATION' && order.deliveredAt && completedAt.getTime() - order.deliveredAt.getTime() < 0) {
        throw new ApiError(409, 'INVALID_DELIVERY_TIME', 'Waktu penerimaan barang tidak valid.');
      }

      // Update Order & Product
      await tx.order.update({
        where: { id: order.id },
        data: { status: 'COMPLETED', completedAt },
      });

      await tx.product.update({
        where: { id: order.productId },
        data: { status: 'SOLD' },
      });

      // Release Escrow to Seller (Net paid amount)
      const seller = await tx.user.findUnique({
        where: { id: order.sellerId },
      });

      const releaseAmount = Number(order.netPaidIdr);
      const sellerNewBalance = Number(seller.walletBalance) + releaseAmount;

      await tx.user.update({
        where: { id: order.sellerId },
        data: { walletBalance: sellerNewBalance },
      });

      await tx.walletTransaction.create({
        data: {
          userId: order.sellerId,
          orderId: order.id,
          type: 'ESCROW_RELEASE',
          amountIdr: releaseAmount,
          balanceAfter: sellerNewBalance,
          description: `Pencairan dana penjualan pesanan #${order.id.slice(0, 8)}`,
        },
      });

      await createNotification(tx, {
        userId: order.sellerId,
        title: 'Pesanan selesai, dana cair',
        body: `Buyer mengonfirmasi penerimaan order #${order.id.slice(0, 8)}. Rp${releaseAmount.toLocaleString('id-ID')} masuk ke saldo seller.`,
        metadata: { orderId: order.id },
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

// 18. POST /api/orders/:id/cancel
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

      if (order.status !== 'PAID_IN_ESCROW' || order.fulfillmentMethod === 'COD') {
        throw new ApiError(
          409,
          'INVALID_ORDER_STATUS',
          'Hanya pesanan berstatus PAID_IN_ESCROW yang dapat dibatalkan. Pesanan yang sudah dikirim (SHIPPED) tidak dapat dibatalkan sepihak.'
        );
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

      if (order.fulfillmentMethod === 'COD') {
        const conversation = await tx.chatConversation.findUnique({ where: { buyerId_sellerId_productId: { buyerId: order.buyerId, sellerId: order.sellerId, productId: order.productId } } });
        if (conversation) {
          const content = `SYSTEM • COD ${order.id.slice(0, 8)} dibatalkan. Refund ${refundAmount.toLocaleString('id-ID')} masuk ke saldo buyer.`;
          await tx.chatMessage.create({ data: { conversationId: conversation.id, senderId: order.buyerId, messageType: 'SYSTEM', content } });
          await tx.chatConversation.update({ where: { id: conversation.id }, data: { lastMessage: content, lastSenderId: order.buyerId } });
        }
      }

      // Restore voucher if applied
      if (order.gameRewardId) {
        await tx.gameReward.update({
          where: { id: order.gameRewardId },
          data: { isClaimed: false },
        });
      }

      await createNotification(tx, {
        userId: order.buyerId === req.user.id ? order.sellerId : order.buyerId,
        title: 'Pesanan dibatalkan',
        body: `Order #${order.id.slice(0, 8)} dibatalkan. Dana Rp${refundAmount.toLocaleString('id-ID')} dikembalikan ke buyer.`,
        metadata: { orderId: order.id },
      });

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

// 19. POST /api/orders/bundle-checkout (FR-58: Bundle & Save Multi-item Checkout)
router.post('/bundle-checkout', requireAuth, async (req, res) => {
  try {
    const { productIds, voucherCode, currencyUsed, shippingAddressId, courierName, shippingCostIdr } = req.body;

    if (!Array.isArray(productIds) || productIds.length < 2) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Bundle & Save minimal memerlukan 2 produk dari penjual yang sama.');
    }

    const result = await prisma.$transaction(async (tx) => {
      // 1. Fetch all products
      const products = await tx.product.findMany({
        where: { id: { in: productIds } },
        include: { seller: true },
      });

      if (products.length !== productIds.length) {
        throw new ApiError(404, 'SOME_PRODUCTS_NOT_FOUND', 'Sebagian produk dalam keranjang borongan tidak ditemukan.');
      }

      // Check all products belong to same seller
      const sellerId = products[0].sellerId;
      const allSameSeller = products.every((p) => p.sellerId === sellerId);
      if (!allSameSeller) {
        throw new ApiError(400, 'DIFFERENT_SELLERS', 'Semua barang dalam Bundle & Save harus berasal dari penjual yang sama.');
      }

      if (sellerId === req.user.id) {
        throw new ApiError(403, 'CANNOT_BUY_OWN_PRODUCT', 'Penjual dilarang membeli barang dagangannya sendiri.');
      }

      const sellerUser = products[0].seller;
      if (sellerUser.isVacationMode) {
        throw new ApiError(400, 'SELLER_ON_VACATION', 'Penjual sedang dalam Mode Libur Toko dan tidak dapat menerima pesanan saat ini.');
      }

      for (const p of products) {
        await assertProductNotAuctionLocked(
          tx,
          p.id,
          `"${p.title}" sedang terikat sesi lelang dan tidak dapat dibeli lewat bundle.`
        );
      }

      // Check all available
      const allAvailable = products.every((p) => p.status === 'AVAILABLE');
      if (!allAvailable) {
        throw new ApiError(409, 'PRODUCT_UNAVAILABLE', 'Salah satu produk sudah tidak tersedia untuk dibeli.');
      }

      // Check timed drops
      const now = new Date();
      for (const p of products) {
        if (p.isTimedDrop && p.dropTimeUtc && now < new Date(p.dropTimeUtc)) {
          throw new ApiError(400, 'DROP_NOT_STARTED', `Drop untuk "${p.title}" belum dimulai.`);
        }
      }

      // Lock all products
      await tx.product.updateMany({
        where: { id: { in: productIds } },
        data: { status: 'IN_ESCROW' },
      });

      // Calculate prices & 10% Bundle Discount
      const totalOriginalPrice = products.reduce((acc, p) => acc + Number(p.priceIdr), 0);
      const bundleDiscountIdr = totalOriginalPrice * 0.10; // 10% bundle discount
      const shippingCost = Number(shippingCostIdr || 0);

      // Voucher if any
      let voucherDiscountIdr = 0;
      let appliedRewardId = null;
      if (voucherCode && voucherCode.trim() !== '') {
        const reward = await tx.gameReward.findFirst({
          where: {
            voucherCode: voucherCode.trim(),
            userId: req.user.id,
            isClaimed: false,
          },
        });
        if (reward) {
          const baseForVoucher = totalOriginalPrice - bundleDiscountIdr;
          voucherDiscountIdr = Math.min(Number(reward.discountAmount), baseForVoucher * 0.25);
          appliedRewardId = reward.id;
          await tx.gameReward.update({
            where: { id: reward.id },
            data: { isClaimed: true },
          });
        }
      }

      const totalDiscountIdr = bundleDiscountIdr + voucherDiscountIdr;
      const netPaidIdr = Math.max(0, totalOriginalPrice - totalDiscountIdr) + shippingCost;

      // Balance check
      const buyer = await tx.user.findUnique({ where: { id: req.user.id } });
      if (Number(buyer.walletBalance) < netPaidIdr) {
        throw new ApiError(400, 'INSUFFICIENT_BALANCE', 'Saldo Hearts Pay tidak mencukupi untuk checkout borongan ini.');
      }

      const newBalance = Number(buyer.walletBalance) - netPaidIdr;
      await tx.user.update({
        where: { id: req.user.id },
        data: { walletBalance: newBalance },
      });

      // Create Orders linked by bundleId
      const bundleId = crypto.randomUUID();
      const createdOrders = [];

      for (let i = 0; i < products.length; i++) {
        const p = products[i];
        const itemAmount = Number(p.priceIdr);
        const itemBundleDiscount = itemAmount * 0.10;
        const itemShippingCost = i === 0 ? shippingCost : 0; // single ongkir assigned to bundle
        const itemNetPaid = Math.max(0, itemAmount - itemBundleDiscount) + itemShippingCost;

        const order = await tx.order.create({
          data: {
            productId: p.id,
            buyerId: req.user.id,
            sellerId,
            gameRewardId: i === 0 ? appliedRewardId : null,
            shippingAddressId: shippingAddressId || null,
            courierName: courierName || 'Reguler Kurir (Bundle)',
            shippingCostIdr: itemShippingCost,
            amountIdr: itemAmount,
            discountIdr: itemBundleDiscount,
            bundleDiscountIdr: itemBundleDiscount,
            netPaidIdr: itemNetPaid,
            bundleId,
            currencyUsed: currencyUsed || 'IDR',
            status: 'PAID_IN_ESCROW',
          },
        });
        createdOrders.push(order);
      }

      await tx.walletTransaction.create({
        data: {
          userId: req.user.id,
          type: 'ESCROW_HOLD',
          amountIdr: -netPaidIdr,
          balanceAfter: newBalance,
          description: `Bundle & Save (${products.length} barang): Diskon 10% Rp${bundleDiscountIdr.toLocaleString('id-ID')} + 1x Ongkir Rp${shippingCost.toLocaleString('id-ID')}`,
        },
      });

      return {
        bundleId,
        orders: createdOrders.map((o) => ({
          id: o.id,
          productId: o.productId,
          status: o.status,
          amountIdr: Number(o.amountIdr),
          discountIdr: Number(o.discountIdr),
          shippingCostIdr: Number(o.shippingCostIdr),
          netPaidIdr: Number(o.netPaidIdr),
        })),
        totalOriginalPrice,
        bundleDiscountIdr,
        shippingCostIdr: shippingCost,
        netPaidIdr,
        walletBalance: newBalance,
      };
    });

    return sendSuccess(res, result, 201);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /orders/bundle-checkout error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses checkout borongan.');
  }
});

// 20. POST /api/orders/:id/dispute (FR-52: Complaint Center & Freeze Escrow)
router.post('/:id/dispute', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;
    const { reason } = req.body;

    if (!reason || reason.trim().length < 3) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Alasan komplain/sengketa wajib diisi minimal 3 karakter.');
    }

    const result = await prisma.$transaction(async (tx) => {
      const order = await tx.order.findUnique({
        where: { id },
      });

      if (!order) {
        throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
      }

      if (order.buyerId !== req.user.id) {
        throw new ApiError(403, 'FORBIDDEN_NOT_BUYER', 'Hanya pembeli yang berhak mengajukan komplain pesanan ini.');
      }

      if (!['SHIPPED', 'DELIVERED_PENDING_CONFIRMATION', 'PAID_IN_ESCROW'].includes(order.status)) {
        throw new ApiError(
          409,
          'INVALID_ORDER_STATUS',
          `Pesanan dalam status ${order.status} tidak dapat diajukan sengketa. Komplain hanya dapat diajukan pada pesanan yang sedang diproses atau dikirim.`
        );
      }

      const disputedAt = new Date();
      const updatedOrder = await tx.order.update({
        where: { id },
        data: {
          status: 'DISPUTED',
          disputeReason: reason.trim(),
          disputedAt,
        },
      });

      await createNotification(tx, {
        userId: order.sellerId,
        title: 'Sengketa diajukan buyer',
        body: `Buyer mengajukan komplain untuk order #${order.id.slice(0, 8)}. Dana escrow dibekukan sampai mediasi selesai.`,
        metadata: { orderId: order.id },
      });

      return {
        order: {
          id: updatedOrder.id,
          status: updatedOrder.status,
          disputeReason: updatedOrder.disputeReason,
          disputedAt: updatedOrder.disputedAt,
        },
        message: 'Komplain berhasil diajukan. Status pesanan diubah menjadi DISPUTED dan pencairan escrow otomatis dibekukan.',
      };
    });

    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /orders/:id/dispute error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengajukan komplain.');
  }
});

// 21. POST /api/orders/:id/resolve-dispute (FR-52: Resolve dispute with refund or release)
router.post('/:id/resolve-dispute', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;
    const { resolution } = req.body;

    if (resolution !== 'REFUND_BUYER' && resolution !== 'RELEASE_SELLER') {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Resolusi harus REFUND_BUYER atau RELEASE_SELLER.');
    }

    const result = await prisma.$transaction(async (tx) => {
      const order = await tx.order.findUnique({
        where: { id },
      });

      if (!order) {
        throw new ApiError(404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
      }

      if (order.status !== 'DISPUTED') {
        throw new ApiError(409, 'NOT_IN_DISPUTE', 'Hanya pesanan berstatus DISPUTED yang dapat diselesaikan sengketanya.');
      }

      if (order.buyerId !== req.user.id && order.sellerId !== req.user.id && req.user.role !== 'ADMIN') {
        throw new ApiError(403, 'FORBIDDEN', 'Hanya pihak terkait atau admin yang berhak menyelesaikan sengketa.');
      }

      if (resolution === 'REFUND_BUYER') {
        await tx.order.update({
          where: { id },
          data: { status: 'CANCELLED', disputeResolution: 'REFUND_BUYER' },
        });

        await tx.product.update({
          where: { id: order.productId },
          data: { status: 'AVAILABLE' },
        });

        const buyer = await tx.user.findUnique({ where: { id: order.buyerId } });
        const refundAmount = Number(order.netPaidIdr);
        const newBalance = Number(buyer.walletBalance) + refundAmount;

        await tx.user.update({
          where: { id: order.buyerId },
          data: { walletBalance: newBalance },
        });

        await tx.walletTransaction.create({
          data: {
            userId: order.buyerId,
            orderId: order.id,
            type: 'ESCROW_REFUND',
            amountIdr: refundAmount,
            balanceAfter: newBalance,
            description: `Refund sengketa pesanan #${order.id.slice(0, 8)}`,
          },
        });

        return { order: { id: order.id, status: 'CANCELLED' }, resolution: 'REFUND_BUYER' };
      } else {
        await tx.order.update({
          where: { id },
          data: { status: 'COMPLETED', completedAt: new Date(), disputeResolution: 'RELEASE_SELLER' },
        });

        await tx.product.update({
          where: { id: order.productId },
          data: { status: 'SOLD' },
        });

        const seller = await tx.user.findUnique({ where: { id: order.sellerId } });
        const releaseAmount = Number(order.netPaidIdr);
        const newBalance = Number(seller.walletBalance) + releaseAmount;

        await tx.user.update({
          where: { id: order.sellerId },
          data: { walletBalance: newBalance },
        });

        await tx.walletTransaction.create({
          data: {
            userId: order.sellerId,
            orderId: order.id,
            type: 'ESCROW_RELEASE',
            amountIdr: releaseAmount,
            balanceAfter: newBalance,
            description: `Pencairan sengketa pesanan #${order.id.slice(0, 8)}`,
          },
        });

        const lastBlock = await tx.blockchainLedger.findFirst({
          where: { productId: order.productId },
          orderBy: { blockIndex: 'desc' },
        });

        const product = await tx.product.findUnique({
          where: { id: order.productId },
        });

        const newBlockIndex = (lastBlock ? lastBlock.blockIndex : 0) + 1;
        const now = new Date();
        const timestampIso = now.toISOString();
        const prevHash = lastBlock ? lastBlock.currentHash : '0'.repeat(64);

        const blockHash = calculateBlockHash({
          blockIndex: newBlockIndex,
          timestampIso,
          productId: order.productId,
          sellerId: order.sellerId,
          buyerId: order.buyerId,
          priceIdr: Number(order.amountIdr),
          conditionSnapshot: product ? product.conditionRating : 'GOOD',
          previousHash: prevHash,
        });

        await tx.blockchainLedger.create({
          data: {
            productId: order.productId,
            blockIndex: newBlockIndex,
            timestamp: now,
            sellerId: order.sellerId,
            buyerId: order.buyerId,
            priceIdr: Number(order.amountIdr),
            conditionSnapshot: product ? product.conditionRating : 'GOOD',
            previousHash: prevHash,
            currentHash: blockHash,
          },
        });

        return { order: { id: order.id, status: 'COMPLETED' }, resolution: 'RELEASE_SELLER' };
      }
    });

    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /orders/:id/resolve-dispute error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses resolusi sengketa.');
  }
});

// 22. POST /api/orders/:id/review (FR-53: Two-Way C2C Review System)
router.post('/:id/review', requireAuth, upload.single('photo'), async (req, res) => {
  try {
    const { id } = req.params;
    const rating = parseInt(req.body.rating, 10);
    const comment = (req.body.comment || '').trim();
    const photoUrl = req.file
      ? (req.file.secure_url || req.file.path)
      : req.body.photoUrl || null;

    if (isNaN(rating) || rating < 1 || rating > 5) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Rating ulasan harus berupa angka antara 1 dan 5 bintang.');
    }

    if (!comment || comment.length < 3) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Komentar ulasan minimal 3 karakter.');
    }

    const order = await prisma.order.findUnique({
      where: { id },
      include: { review: true },
    });

    if (!order) {
      return sendError(res, 404, 'ORDER_NOT_FOUND', 'Pesanan tidak ditemukan.');
    }

    if (order.buyerId !== req.user.id) {
      return sendError(res, 403, 'FORBIDDEN_NOT_BUYER', 'Hanya pembeli yang berhak memberikan ulasan untuk pesanan ini.');
    }

    if (order.status !== 'COMPLETED') {
      return sendError(res, 409, 'ORDER_NOT_COMPLETED', 'Ulasan hanya dapat diberikan setelah pesanan berstatus COMPLETED (selesai).');
    }

    if (order.review) {
      return sendError(res, 409, 'ALREADY_REVIEWED', 'Pesanan ini sudah pernah diberikan ulasan.');
    }

    const review = await prisma.review.create({
      data: {
        orderId: order.id,
        reviewerId: req.user.id,
        sellerId: order.sellerId,
        productId: order.productId,
        rating,
        comment,
        photoUrl,
      },
      include: {
        reviewer: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
      },
    });

    return sendSuccess(res, { review, message: 'Ulasan berhasil disimpan. Terima kasih atas masukan Anda!' }, 201);
  } catch (error) {
    console.error('POST /orders/:id/review error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyimpan ulasan pesanan.');
  }
});

module.exports = router;
