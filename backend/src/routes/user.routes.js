const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const upload = require('../middlewares/upload.middleware');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();

const topupSchema = z.object({
  amountIdr: z.number().min(10000, 'Top-up minimal Rp10.000').max(10000000, 'Top-up maksimal Rp10.000.000'),
});

// 4. GET /api/users/me
router.get('/me', requireAuth, async (req, res) => {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.user.id },
    });

    if (!user) {
      return sendError(res, 404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
    }

    return sendSuccess(res, {
      id: user.id,
      fullName: user.fullName,
      username: user.username,
      email: user.email,
      avatarUrl: user.avatarUrl,
      walletBalance: Number(user.walletBalance),
      biometricEnabled: user.biometricEnabled,
      latitude: user.latitude,
      longitude: user.longitude,
    });
  } catch (error) {
    console.error('GET /users/me error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat profil pengguna.');
  }
});

// 5. PUT /api/users/profile
router.put('/profile', requireAuth, upload.single('avatar'), async (req, res) => {
  try {
    const { fullName, biometricEnabled, latitude, longitude } = req.body;
    const updateData = {};

    if (fullName !== undefined && fullName.trim() !== '') {
      updateData.fullName = fullName.trim();
    }

    if (biometricEnabled !== undefined) {
      updateData.biometricEnabled = biometricEnabled === 'true' || biometricEnabled === true;
    }

    if (latitude !== undefined && latitude !== '') {
      const lat = parseFloat(latitude);
      if (!isNaN(lat)) updateData.latitude = lat;
    }

    if (longitude !== undefined && longitude !== '') {
      const lng = parseFloat(longitude);
      if (!isNaN(lng)) updateData.longitude = lng;
    }

    if (req.file) {
      updateData.avatarUrl = `/uploads/${req.file.filename}`;
    }

    const updatedUser = await prisma.user.update({
      where: { id: req.user.id },
      data: updateData,
    });

    return sendSuccess(res, {
      user: {
        id: updatedUser.id,
        fullName: updatedUser.fullName,
        username: updatedUser.username,
        email: updatedUser.email,
        avatarUrl: updatedUser.avatarUrl,
        walletBalance: Number(updatedUser.walletBalance),
        biometricEnabled: updatedUser.biometricEnabled,
        latitude: updatedUser.latitude,
        longitude: updatedUser.longitude,
      },
    });
  } catch (error) {
    console.error('PUT /users/profile error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui profil pengguna.');
  }
});

// 6. POST /api/users/wallet/topup
router.post('/wallet/topup', requireAuth, validateBody(topupSchema), async (req, res) => {
  try {
    const { amountIdr } = req.body;

    const result = await prisma.$transaction(async (tx) => {
      const user = await tx.user.findUnique({
        where: { id: req.user.id },
      });

      const currentBalance = Number(user.walletBalance);
      const balanceAfter = currentBalance + Number(amountIdr);

      const updatedUser = await tx.user.update({
        where: { id: req.user.id },
        data: { walletBalance: balanceAfter },
      });

      const txRecord = await tx.walletTransaction.create({
        data: {
          userId: req.user.id,
          type: 'TOPUP',
          amountIdr: Number(amountIdr),
          balanceAfter,
          description: 'Simulasi Top-Up Saldo Hearts Pay',
        },
      });

      return {
        walletBalance: Number(updatedUser.walletBalance),
        transaction: {
          id: txRecord.id,
          type: txRecord.type,
          amountIdr: Number(txRecord.amountIdr),
          balanceAfter: Number(txRecord.balanceAfter),
          description: txRecord.description,
          createdAt: txRecord.createdAt,
        },
      };
    });

    return sendSuccess(res, result);
  } catch (error) {
    console.error('POST /users/wallet/topup error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses top-up saldo.');
  }
});

// 7. GET /api/users/wallet/transactions
router.get('/wallet/transactions', requireAuth, async (req, res) => {
  try {
    const transactions = await prisma.walletTransaction.findMany({
      where: { userId: req.user.id },
      orderBy: { createdAt: 'desc' },
    });

    const formatted = transactions.map((t) => ({
      id: t.id,
      orderId: t.orderId,
      type: t.type,
      amountIdr: Number(t.amountIdr),
      balanceAfter: Number(t.balanceAfter),
      description: t.description,
      createdAt: t.createdAt,
    }));

    return sendSuccess(res, { transactions: formatted });
  } catch (error) {
    console.error('GET /users/wallet/transactions error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat riwayat mutasi dompet.');
  }
});

module.exports = router;
