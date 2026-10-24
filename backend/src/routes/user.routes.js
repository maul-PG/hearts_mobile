const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError, ApiError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { upload, uploadKyc } = require('../middlewares/upload.middleware');
const { validateBody } = require('../middlewares/validate.middleware');
const { verifyKycAi } = require('../config/gemini');
const { CLOUDINARY_FOLDER, uploadBuffer } = require('../config/cloudinary');
const { getBuyerRiskSummary } = require('../utils/buyerRisk.util');

const router = express.Router();

const topupSchema = z.object({
  amountIdr: z.number().min(10000, 'Top-up minimal Rp10.000').max(10000000, 'Top-up maksimal Rp10.000.000'),
});

const withdrawSchema = z.object({
  amountIdr: z.number().min(10000, 'Penarikan saldo minimal Rp10.000'),
  destinationType: z.enum(['BANK', 'EWALLET'], {
    errorMap: () => ({ message: "Tipe tujuan harus 'BANK' atau 'EWALLET'" }),
  }),
  destinationName: z.string().min(1, 'Nama bank atau e-wallet tujuan wajib diisi'),
  accountNumber: z.string().min(1, 'Nomor rekening atau nomor telepon tujuan wajib diisi'),
  accountHolderName: z.string().min(1, 'Nama pemilik rekening wajib diisi'),
});

const deviceTokenSchema = z.object({
  token: z.string().trim().min(10, 'Token perangkat tidak valid').max(255),
});

// 4. GET /api/users/me
router.get('/:id/public-profile', requireAuth, async (req, res) => {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.params.id },
      select: { id: true, fullName: true, username: true, avatarUrl: true, bio: true, isKycVerified: true, isAuctionBlacklisted: true, buyerRiskFlag: true, createdAt: true, addresses: { where: { isPrimary: true }, select: { regencyName: true, provinceName: true }, take: 1 }, _count: { select: { products: true, ordersSold: true, reviewsReceived: true } }, reviewsReceived: { take: 20, orderBy: { createdAt: 'desc' }, select: { rating: true, comment: true, createdAt: true, reviewer: { select: { username: true, avatarUrl: true } } } } },
    });
    if (!user) return sendError(res, 404, 'USER_NOT_FOUND', 'Profil tidak ditemukan.');
    const aggregate = await prisma.review.aggregate({ where: { sellerId: user.id }, _avg: { rating: true } });
    const buyerRisk = await getBuyerRiskSummary(prisma, user.id);
    return sendSuccess(res, { profile: { ...user, buyerRisk, city: user.addresses[0]?.regencyName ?? null, province: user.addresses[0]?.provinceName ?? null, rating: aggregate._avg.rating ? Number(aggregate._avg.rating.toFixed(1)) : null, reviewCount: user._count.reviewsReceived, productCount: user._count.products, completedSales: user._count.ordersSold, addresses: undefined } });
  } catch (error) {
    console.error('GET /users/:id/public-profile error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat profil publik.');
  }
});

router.get('/notifications', requireAuth, async (req, res) => {
  try {
    const notifications = await prisma.notification.findMany({ where: { userId: req.user.id }, orderBy: { createdAt: 'desc' }, take: 100 });
    return sendSuccess(res, { notifications });
  } catch (error) {
    console.error('GET /users/notifications error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat notifikasi.');
  }
});

router.patch('/notifications/:id/read', requireAuth, async (req, res) => {
  try {
    const notification = await prisma.notification.updateMany({ where: { id: req.params.id, userId: req.user.id }, data: { isRead: true } });
    return sendSuccess(res, { updated: notification.count === 1 });
  } catch (error) {
    console.error('PATCH /users/notifications/:id/read error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui notifikasi.');
  }
});

router.post('/device-token', requireAuth, validateBody(deviceTokenSchema), async (req, res) => {
  try {
    const { token } = req.body;
    await prisma.$transaction([
      prisma.user.updateMany({
        where: { deviceToken: token, NOT: { id: req.user.id } },
        data: { deviceToken: null },
      }),
      prisma.user.update({
        where: { id: req.user.id },
        data: { deviceToken: token },
      }),
    ]);
    return sendSuccess(res, { registered: true });
  } catch (error) {
    console.error('POST /users/device-token error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyimpan token perangkat.');
  }
});

router.delete('/device-token', requireAuth, async (req, res) => {
  try {
    await prisma.user.updateMany({
      where: { id: req.user.id, deviceToken: { not: null } },
      data: { deviceToken: null },
    });
    return sendSuccess(res, { registered: false });
  } catch (error) {
    console.error('DELETE /users/device-token error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menghapus token perangkat.');
  }
});

router.get('/me', requireAuth, async (req, res) => {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.user.id },
    });

    if (!user) {
      return sendError(res, 404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
    }

    // Calculate seller rating aggregate
    const reviewAgg = await prisma.review.aggregate({
      where: { sellerId: user.id },
      _avg: { rating: true },
      _count: { rating: true },
    });

    return sendSuccess(res, {
      id: user.id,
      fullName: user.fullName,
      username: user.username,
      email: user.email,
      phone: user.phone,
      avatarUrl: user.avatarUrl,
      isKycVerified: user.isKycVerified,
      kycDocumentUrl: user.kycDocumentUrl,
      walletBalance: Number(user.walletBalance),
      isAuctionBlacklisted: user.isAuctionBlacklisted,
      auctionDefaultCount: user.auctionDefaultCount,
      auctionBlacklistedAt: user.auctionBlacklistedAt,
      auctionBlacklistReason: user.auctionBlacklistReason,
      biometricEnabled: user.biometricEnabled,
      latitude: user.latitude,
      longitude: user.longitude,
      isVacationMode: user.isVacationMode,
      vacationMessage: user.vacationMessage,
      role: user.role,
      sellerRating: reviewAgg._avg.rating ? Number(reviewAgg._avg.rating.toFixed(1)) : 5.0,
      totalReviews: reviewAgg._count.rating || 0,
      bio: user.bio || '',
    });
  } catch (error) {
    console.error('GET /users/me error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat profil pengguna.');
  }
});

// 5. PUT /api/users/profile
router.put('/profile', requireAuth, upload.single('avatar'), async (req, res) => {
  try {
    const { fullName, biometricEnabled, latitude, longitude, phone, isVacationMode, vacationMessage, bio } = req.body;
    const updateData = {};

    if (fullName !== undefined && fullName.trim() !== '') {
      updateData.fullName = fullName.trim();
    }

    if (phone !== undefined && phone.trim() !== '') {
      updateData.phone = phone.trim();
    }

    if (bio !== undefined) {
      updateData.bio = typeof bio === 'string' ? bio.trim() : null;
    }

    if (biometricEnabled !== undefined) {
      updateData.biometricEnabled = biometricEnabled === 'true' || biometricEnabled === true;
    }

    if (isVacationMode !== undefined) {
      updateData.isVacationMode = isVacationMode === 'true' || isVacationMode === true;
    }

    if (vacationMessage !== undefined) {
      updateData.vacationMessage = vacationMessage ? vacationMessage.trim() : null;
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
      updateData.avatarUrl = req.file.secure_url || req.file.path;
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
        phone: updatedUser.phone,
        avatarUrl: updatedUser.avatarUrl,
        isKycVerified: updatedUser.isKycVerified,
        kycDocumentUrl: updatedUser.kycDocumentUrl,
        walletBalance: Number(updatedUser.walletBalance),
        biometricEnabled: updatedUser.biometricEnabled,
        latitude: updatedUser.latitude,
        longitude: updatedUser.longitude,
        bio: updatedUser.bio || '',
        isVacationMode: updatedUser.isVacationMode,
        vacationMessage: updatedUser.vacationMessage,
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

// 6b. POST /api/users/wallet/withdraw (FR-67)
router.post('/wallet/withdraw', requireAuth, validateBody(withdrawSchema), async (req, res) => {
  try {
    const { amountIdr, destinationType, destinationName, accountNumber, accountHolderName } = req.body;

    const result = await prisma.$transaction(async (tx) => {
      const user = await tx.user.findUnique({
        where: { id: req.user.id },
      });

      if (!user) {
        throw new ApiError(404, 'USER_NOT_FOUND', 'Pengguna tidak ditemukan.');
      }

      const currentBalance = Number(user.walletBalance);
      if (currentBalance < Number(amountIdr)) {
        throw new ApiError(400, 'INSUFFICIENT_BALANCE', 'Saldo Hearts Pay tidak mencukupi untuk melakukan penarikan.');
      }

      const balanceAfter = currentBalance - Number(amountIdr);

      const updatedUser = await tx.user.update({
        where: { id: req.user.id },
        data: { walletBalance: balanceAfter },
      });

      const txRecord = await tx.walletTransaction.create({
        data: {
          userId: req.user.id,
          type: 'WITHDRAWAL',
          amountIdr: -Number(amountIdr),
          balanceAfter,
          description: `Penarikan saldo ke ${destinationName} - ${accountNumber} (${accountHolderName})`,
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
          destinationType,
          destinationName,
          accountNumber,
          accountHolderName,
          createdAt: txRecord.createdAt,
        },
      };
    });

    return sendSuccess(res, result);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /users/wallet/withdraw error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses penarikan saldo dompet.');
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
      auctionId: t.auctionId,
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

// 8. POST /api/users/kyc/verify (FR-43: AI OCR KTP Document Verification)
router.post('/kyc/verify', requireAuth, uploadKyc.single('document'), async (req, res) => {
  try {
    if (!req.file) {
      return sendError(res, 400, 'FILE_REQUIRED', 'Foto kartu identitas (KTP/ID Card) wajib diunggah.');
    }

    const imageBuffer = req.file.buffer;
    const mimeType = req.file.mimetype || 'image/jpeg';
    const originalname = req.file.originalname;

    const kycResult = await verifyKycAi({
      imageBuffer,
      mimeType,
      originalname,
    });

    const uploadedDocument = await uploadBuffer(req.file.buffer, {
      folder: `${CLOUDINARY_FOLDER}/kyc`,
      type: 'private',
      transformation: { width: 1600, crop: 'limit', quality: 'auto' },
    });

    const updatedUser = await prisma.user.update({
      where: { id: req.user.id },
      data: {
        isKycVerified: true,
        kycDocumentPublicId: uploadedDocument.public_id,
        kycDocumentUrl: null,
        kycVerifiedAt: new Date(),
      },
    });

    return sendSuccess(res, {
      isKycVerified: true,
      kycDocumentUrl: updatedUser.kycDocumentUrl,
      verificationDetails: kycResult,
      user: {
        id: updatedUser.id,
        fullName: updatedUser.fullName,
        username: updatedUser.username,
        email: updatedUser.email,
        phone: updatedUser.phone,
        avatarUrl: updatedUser.avatarUrl,
        isKycVerified: updatedUser.isKycVerified,
        kycDocumentUrl: updatedUser.kycDocumentUrl,
        walletBalance: Number(updatedUser.walletBalance),
        biometricEnabled: updatedUser.biometricEnabled,
      },
      message: 'Verifikasi KYC KTP berhasil! Centang Biru Penjual Terverifikasi aktif.',
    });
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /users/kyc/verify error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses verifikasi KYC dokumen identitas.');
  }
});

const addressSchema = z.object({
  recipientName: z.string().min(2, 'Nama penerima minimal 2 karakter'),
  phone: z.string().min(8, 'Nomor telepon minimal 8 karakter'),
  provinceId: z.string().min(1, 'ID Provinsi wajib diisi'),
  provinceName: z.string().min(1, 'Nama Provinsi wajib diisi'),
  regencyId: z.string().min(1, 'ID Kota/Kabupaten wajib diisi'),
  regencyName: z.string().min(1, 'Nama Kota/Kabupaten wajib diisi'),
  districtId: z.string().min(1, 'ID Kecamatan wajib diisi'),
  districtName: z.string().min(1, 'Nama Kecamatan wajib diisi'),
  streetAddress: z.string().min(5, 'Detail jalan dan alamat minimal 5 karakter'),
  postalCode: z.string().min(3, 'Kode pos minimal 3 digit'),
  isPrimary: z.boolean().optional(),
});

// 9. GET /api/users/addresses (FR-48: List User Addresses)
router.get('/addresses', requireAuth, async (req, res) => {
  try {
    const addresses = await prisma.userAddress.findMany({
      where: { userId: req.user.id },
      orderBy: [{ isPrimary: 'desc' }, { createdAt: 'desc' }],
    });

    return sendSuccess(res, { addresses });
  } catch (error) {
    console.error('GET /users/addresses error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat buku alamat pengiriman.');
  }
});

// 10. POST /api/users/addresses (FR-48: Add New Address)
router.post('/addresses', requireAuth, validateBody(addressSchema), async (req, res) => {
  try {
    const {
      recipientName,
      phone,
      provinceId,
      provinceName,
      regencyId,
      regencyName,
      districtId,
      districtName,
      streetAddress,
      postalCode,
      isPrimary,
    } = req.body;

    const existingCount = await prisma.userAddress.count({
      where: { userId: req.user.id },
    });

    const shouldBePrimary = isPrimary === true || existingCount === 0;

    const newAddress = await prisma.$transaction(async (tx) => {
      if (shouldBePrimary) {
        await tx.userAddress.updateMany({
          where: { userId: req.user.id },
          data: { isPrimary: false },
        });
      }

      return await tx.userAddress.create({
        data: {
          userId: req.user.id,
          recipientName,
          phone,
          provinceId,
          provinceName,
          regencyId,
          regencyName,
          districtId,
          districtName,
          streetAddress,
          postalCode,
          isPrimary: shouldBePrimary,
        },
      });
    });

    return sendSuccess(res, { address: newAddress }, 201);
  } catch (error) {
    console.error('POST /users/addresses error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyimpan alamat pengiriman baru.');
  }
});

// 10b. PUT /api/users/addresses/:id (FR-64: Update Existing Address)
router.put('/addresses/:id', requireAuth, validateBody(addressSchema), async (req, res) => {
  try {
    const { id } = req.params;
    const {
      recipientName,
      phone,
      provinceId,
      provinceName,
      regencyId,
      regencyName,
      districtId,
      districtName,
      streetAddress,
      postalCode,
      isPrimary,
    } = req.body;

    const existing = await prisma.userAddress.findUnique({
      where: { id },
    });

    if (!existing || existing.userId !== req.user.id) {
      return sendError(res, 404, 'ADDRESS_NOT_FOUND', 'Alamat tidak ditemukan.');
    }

    const updatedAddress = await prisma.$transaction(async (tx) => {
      if (isPrimary === true) {
        await tx.userAddress.updateMany({
          where: { userId: req.user.id, NOT: { id } },
          data: { isPrimary: false },
        });
      }

      return await tx.userAddress.update({
        where: { id },
        data: {
          recipientName,
          phone,
          provinceId,
          provinceName,
          regencyId,
          regencyName,
          districtId,
          districtName,
          streetAddress,
          postalCode,
          isPrimary: isPrimary !== undefined ? isPrimary : existing.isPrimary,
        },
      });
    });

    return sendSuccess(res, { address: updatedAddress });
  } catch (error) {
    console.error('PUT /users/addresses/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui alamat pengiriman.');
  }
});

// 11. PUT & PATCH /api/users/addresses/:id/primary (FR-48/FR-64: Set Address as Primary)
const setPrimaryAddressHandler = async (req, res) => {
  try {
    const { id } = req.params;

    const address = await prisma.userAddress.findUnique({
      where: { id },
    });

    if (!address || address.userId !== req.user.id) {
      return sendError(res, 404, 'ADDRESS_NOT_FOUND', 'Alamat tidak ditemukan.');
    }

    await prisma.$transaction([
      prisma.userAddress.updateMany({
        where: { userId: req.user.id },
        data: { isPrimary: false },
      }),
      prisma.userAddress.update({
        where: { id },
        data: { isPrimary: true },
      }),
    ]);

    return sendSuccess(res, { message: 'Alamat utama berhasil diperbarui.' });
  } catch (error) {
    console.error('SET PRIMARY /users/addresses/:id/primary error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menetapkan alamat utama.');
  }
};

router.put('/addresses/:id/primary', requireAuth, setPrimaryAddressHandler);
router.patch('/addresses/:id/primary', requireAuth, setPrimaryAddressHandler);

// 12. DELETE /api/users/addresses/:id (FR-48: Delete Address)
router.delete('/addresses/:id', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;

    const address = await prisma.userAddress.findUnique({
      where: { id },
    });

    if (!address || address.userId !== req.user.id) {
      return sendError(res, 404, 'ADDRESS_NOT_FOUND', 'Alamat tidak ditemukan.');
    }

    await prisma.userAddress.delete({
      where: { id },
    });

    // If deleted address was primary, make the latest one primary if any exists
    if (address.isPrimary) {
      const nextLatest = await prisma.userAddress.findFirst({
        where: { userId: req.user.id },
        orderBy: { createdAt: 'desc' },
      });
      if (nextLatest) {
        await prisma.userAddress.update({
          where: { id: nextLatest.id },
          data: { isPrimary: true },
        });
      }
    }

    return sendSuccess(res, { message: 'Alamat berhasil dihapus.' });
  } catch (error) {
    console.error('DELETE /users/addresses/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menghapus alamat pengiriman.');
  }
});

// 13. GET /api/users/:id/reviews (FR-53: Two-Way C2C Review System)
router.get('/:id/reviews', async (req, res) => {
  try {
    const { id } = req.params;

    const reviews = await prisma.review.findMany({
      where: { sellerId: id },
      orderBy: { createdAt: 'desc' },
      include: {
        reviewer: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
        product: {
          select: { id: true, title: true, imageUrl: true },
        },
      },
    });

    const agg = await prisma.review.aggregate({
      where: { sellerId: id },
      _avg: { rating: true },
      _count: { rating: true },
    });

    const averageRating = agg._avg.rating ? Number(agg._avg.rating.toFixed(1)) : 5.0;
    const totalReviews = agg._count.rating || 0;

    return sendSuccess(res, {
      averageRating,
      totalReviews,
      reviews,
    });
  } catch (error) {
    console.error('GET /users/:id/reviews error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat ulasan pengguna.');
  }
});

module.exports = router;
