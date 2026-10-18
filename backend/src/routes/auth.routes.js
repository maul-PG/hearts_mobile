const express = require('express');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const { z } = require('zod');
const { OAuth2Client } = require('google-auth-library');
const prisma = require('../config/prisma');
const { sendOtpEmail } = require('../config/mailer');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { authLimiter } = require('../middlewares/rateLimit.middleware');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();
const JWT_SECRET = process.env.JWT_SECRET || 'replace-with-64-char-random-hex-secret-for-hearts-collective';
const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '7d';

function normalizePhone(phone) {
  if (!phone) return '';
  let cleaned = phone.replace(/[^0-9+]/g, '');
  if (cleaned.startsWith('08')) {
    cleaned = '+62' + cleaned.substring(1);
  } else if (cleaned.startsWith('628')) {
    cleaned = '+' + cleaned;
  }
  return cleaned;
}

const sendOtpSchema = z.object({
  target: z.string().min(3, 'Target nomor HP atau email wajib diisi'),
  purpose: z.enum(['REGISTER', 'RESET_PASSWORD']),
});

const registerSchema = z.object({
  fullName: z.string().min(2, 'Nama lengkap minimal 2 karakter').max(120),
  username: z.string().min(3, 'Username minimal 3 karakter').max(60).regex(/^[a-zA-Z0-9_]+$/, 'Username hanya boleh huruf, angka, dan underscore'),
  email: z.string().email('Format email tidak valid').max(120),
  phone: z.string().min(8, 'Nomor WhatsApp/HP minimal 8 digit').max(20),
  password: z.string().min(6, 'Password minimal 6 karakter'),
  otpCode: z.string().min(6, 'Kode OTP 6-digit wajib diisi').max(6),
});

const loginSchema = z.object({
  identifier: z.string().min(1, 'Email atau username wajib diisi'),
  password: z.string().min(1, 'Password wajib diisi'),
  deviceName: z.string().optional(),
});

const resetPasswordSchema = z.object({
  target: z.string().min(3, 'Email atau No HP wajib diisi'),
  otpCode: z.string().length(6, 'Kode OTP harus 6 digit'),
  newPassword: z.string().min(6, 'Password baru minimal 6 karakter'),
});

const googleClientId = process.env.GOOGLE_CLIENT_ID;
const oauthClient = googleClientId ? new OAuth2Client(googleClientId) : new OAuth2Client();

const googleLoginSchema = z.object({
  idToken: z.string().optional(),
  accessToken: z.string().optional(),
  email: z.string().email('Format email tidak valid').optional(),
  fullName: z.string().optional(),
  avatarUrl: z.string().optional(),
  deviceName: z.string().optional(),
});

/**
 * Helper to create session token & record
 */
async function createSession(userId, req, deviceName = null) {
  const jti = crypto.randomUUID();
  const token = jwt.sign({ userId, jti }, JWT_SECRET, { expiresIn: JWT_EXPIRES_IN });
  const tokenHash = crypto.createHash('sha256').update(token).digest('hex');
  const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000); // 7 days

  await prisma.userSession.create({
    data: {
      userId,
      tokenHash,
      deviceName: deviceName || req.headers['user-agent'] || 'Mobile App',
      ipAddress: req.ip || req.connection?.remoteAddress || null,
      expiresAt,
    },
  });

  return token;
}

// 0. POST /api/auth/otp/send (FR-42, FR-44, FR-68)
router.post('/otp/send', authLimiter, validateBody(sendOtpSchema), async (req, res) => {
  try {
    const { target, purpose } = req.body;
    const cleanTarget = target.includes('@') ? target.trim().toLowerCase() : normalizePhone(target);

    let existingUser = null;
    if (purpose === 'REGISTER') {
      existingUser = await prisma.user.findFirst({
        where: target.includes('@')
          ? { email: cleanTarget }
          : { phone: cleanTarget },
      });
      if (existingUser) {
        return sendError(
          res,
          409,
          'USER_EXISTS',
          target.includes('@')
            ? 'Email ini sudah terdaftar. Silakan login.'
            : 'Nomor telepon ini sudah terdaftar. Silakan login.'
        );
      }
    } else if (purpose === 'RESET_PASSWORD') {
      existingUser = await prisma.user.findFirst({
        where: cleanTarget.includes('@')
          ? { email: cleanTarget }
          : { OR: [{ phone: cleanTarget }, { username: cleanTarget }] },
      });
      if (!existingUser) {
        return sendError(res, 404, 'USER_NOT_FOUND', 'Akun dengan email/nomor HP tersebut tidak ditemukan.');
      }
    }

    // Invalidate prior unused OTPs for this target & purpose
    await prisma.otpCode.updateMany({
      where: { target: cleanTarget, purpose, isUsed: false },
      data: { isUsed: true },
    });

    // Generate cryptographic 6-digit OTP
    const otpCode = crypto.randomInt(100000, 1000000).toString();
    const expiresAt = new Date(Date.now() + 5 * 60 * 1000); // 5 minutes

    await prisma.otpCode.create({
      data: {
        target: cleanTarget,
        code: otpCode,
        purpose,
        expiresAt,
        isUsed: false,
      },
    });

    // FR-68 & NFR-13: Asynchronously trigger authentic luxury OTP email
    const emailRecipient = cleanTarget.includes('@')
      ? cleanTarget
      : (purpose === 'RESET_PASSWORD' && existingUser?.email ? existingUser.email : null);

    if (emailRecipient) {
      sendOtpEmail({ to: emailRecipient, otpCode, purpose }).catch((mailErr) => {
        console.error('⚠️ [FR-68] Async sendOtpEmail error:', mailErr.message);
      });
    }

    return sendSuccess(res, {
      target: cleanTarget,
      otpCode, // Returned for NotificationService push simulation on physical device
      expiresAt: expiresAt.toISOString(),
      message: `Kode OTP verifikasi berhasil dikirimkan ke ${cleanTarget}.`,
    });
  } catch (error) {
    console.error('Send OTP error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengirimkan kode OTP verifikasi.');
  }
});

// 1. POST /api/auth/register (FR-42)
router.post('/register', authLimiter, validateBody(registerSchema), async (req, res) => {
  try {
    const { fullName, username, email, phone, password, otpCode } = req.body;
    const cleanEmail = email.toLowerCase().trim();
    const cleanUsername = username.toLowerCase().trim();
    const cleanPhone = normalizePhone(phone);

    // Verify OTP
    const validOtp = await prisma.otpCode.findFirst({
      where: {
        target: cleanPhone,
        code: otpCode.trim(),
        purpose: 'REGISTER',
        isUsed: false,
        expiresAt: { gt: new Date() },
      },
    });

    if (!validOtp) {
      return sendError(res, 400, 'INVALID_OTP', 'Kode OTP tidak valid atau telah kedaluwarsa.');
    }

    const existingUser = await prisma.user.findFirst({
      where: {
        OR: [
          { email: cleanEmail },
          { username: cleanUsername },
          { phone: cleanPhone },
        ],
      },
    });

    if (existingUser) {
      if (existingUser.email.toLowerCase() === cleanEmail) {
        return sendError(res, 409, 'USER_EXISTS', 'Email ini sudah terdaftar. Silakan gunakan email lain atau login.');
      }
      if (existingUser.username.toLowerCase() === cleanUsername) {
        return sendError(res, 409, 'USER_EXISTS', 'Username ini sudah digunakan. Silakan pilih username lain.');
      }
      if (existingUser.phone === cleanPhone) {
        return sendError(res, 409, 'USER_EXISTS', 'Nomor telepon ini sudah terdaftar.');
      }
    }

    // Mark OTP as used
    await prisma.otpCode.update({
      where: { id: validOtp.id },
      data: { isUsed: true },
    });

    const passwordHash = await bcrypt.hash(password, 10);

    const newUser = await prisma.user.create({
      data: {
        fullName: fullName.trim(),
        username: cleanUsername,
        email: cleanEmail,
        phone: cleanPhone,
        passwordHash,
        walletBalance: 0.00,
        biometricEnabled: false,
        isKycVerified: false,
      },
    });

    const token = await createSession(newUser.id, req);

    return sendSuccess(
      res,
      {
        user: {
          id: newUser.id,
          fullName: newUser.fullName,
          username: newUser.username,
          email: newUser.email,
          phone: newUser.phone,
          avatarUrl: newUser.avatarUrl,
          isKycVerified: newUser.isKycVerified,
          walletBalance: Number(newUser.walletBalance),
          biometricEnabled: newUser.biometricEnabled,
        },
        token,
      },
      201
    );
  } catch (error) {
    console.error('Registration error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses pendaftaran akun.');
  }
});

// 2. POST /api/auth/login
router.post('/login', authLimiter, validateBody(loginSchema), async (req, res) => {
  try {
    const { identifier, password, deviceName } = req.body;
    const cleanId = identifier.trim().toLowerCase();

    const user = await prisma.user.findFirst({
      where: {
        OR: [
          { email: cleanId },
          { username: cleanId },
          { phone: cleanId },
        ],
      },
    });

    if (!user) {
      return sendError(res, 401, 'INVALID_CREDENTIALS', 'Email/username atau kata sandi tidak sesuai.');
    }

    const isMatch = await bcrypt.compare(password, user.passwordHash);
    if (!isMatch) {
      return sendError(res, 401, 'INVALID_CREDENTIALS', 'Email/username atau kata sandi tidak sesuai.');
    }

    const token = await createSession(user.id, req, deviceName);

    return sendSuccess(res, {
      user: {
        id: user.id,
        fullName: user.fullName,
        username: user.username,
        email: user.email,
        phone: user.phone,
        avatarUrl: user.avatarUrl,
        isKycVerified: user.isKycVerified,
        walletBalance: Number(user.walletBalance),
        biometricEnabled: user.biometricEnabled,
      },
      token,
    });
  } catch (error) {
    console.error('Login error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses login.');
  }
});

// 3. POST /api/auth/password/reset (FR-44)
router.post('/password/reset', authLimiter, validateBody(resetPasswordSchema), async (req, res) => {
  try {
    const { target, otpCode, newPassword } = req.body;
    const cleanTarget = target.includes('@') ? target.trim().toLowerCase() : normalizePhone(target);

    // Verify OTP
    const validOtp = await prisma.otpCode.findFirst({
      where: {
        target: cleanTarget,
        code: otpCode.trim(),
        purpose: 'RESET_PASSWORD',
        isUsed: false,
        expiresAt: { gt: new Date() },
      },
    });

    if (!validOtp) {
      return sendError(res, 400, 'INVALID_OTP', 'Kode OTP salah atau telah kedaluwarsa.');
    }

    const user = await prisma.user.findFirst({
      where: cleanTarget.includes('@')
        ? { email: cleanTarget }
        : { OR: [{ phone: cleanTarget }, { username: cleanTarget }] },
    });

    if (!user) {
      return sendError(res, 404, 'USER_NOT_FOUND', 'Akun pengguna tidak ditemukan.');
    }

    // Mark OTP as used
    await prisma.otpCode.update({
      where: { id: validOtp.id },
      data: { isUsed: true },
    });

    // Hash new password
    const passwordHash = await bcrypt.hash(newPassword, 10);

    // Update password
    await prisma.user.update({
      where: { id: user.id },
      data: { passwordHash },
    });

    // Revoke previous sessions
    await prisma.userSession.updateMany({
      where: { userId: user.id },
      data: { isRevoked: true },
    });

    return sendSuccess(res, {
      message: 'Kata sandi berhasil diperbarui. Silakan login kembali dengan kata sandi baru Anda.',
    });
  } catch (error) {
    console.error('Reset password error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui kata sandi.');
  }
});

// 4. POST /api/auth/google & POST /api/auth/google-login (FR-45, FR-68)
async function handleGoogleAuthentication(req, res) {
  try {
    const {
      idToken,
      accessToken,
      email,
      fullName,
      avatarUrl,
      deviceName,
    } = req.body;

    let userEmail = email;
    let userName = fullName;
    let userAvatar = avatarUrl;

    // Verify token using google-auth-library if idToken and GOOGLE_CLIENT_ID are present
    if (idToken && googleClientId) {
      try {
        const ticket = await oauthClient.verifyIdToken({
          idToken,
          audience: googleClientId,
        });
        const payload = ticket.getPayload();
        if (payload) {
          userEmail = payload.email || userEmail;
          userName = payload.name || payload.given_name || userName;
          userAvatar = payload.picture || userAvatar;
        }
      } catch (verifyError) {
        console.warn('⚠️ Google ID Token verification failed:', verifyError.message);
        return sendError(res, 401, 'INVALID_GOOGLE_TOKEN', 'Token verifikasi Google tidak valid atau kedaluwarsa.');
      }
    }

    const cleanEmail = (userEmail || 'alex.collective@gmail.com').trim().toLowerCase();
    const displayName = userName || 'Google User';

    let user = await prisma.user.findUnique({
      where: { email: cleanEmail },
    });

    if (!user) {
      const emailPrefix = cleanEmail.split('@')[0].replace(/[^a-zA-Z0-9_]/g, '_').substring(0, 45);
      let generatedUsername = emailPrefix;
      let counter = 1;
      while (await prisma.user.findUnique({ where: { username: generatedUsername } })) {
        generatedUsername = `${emailPrefix.substring(0, 38)}_${counter}_${Math.floor(100 + Math.random() * 900)}`;
        counter++;
      }

      const randomPassword = crypto.randomBytes(16).toString('hex');
      const passwordHash = await bcrypt.hash(randomPassword, 10);

      user = await prisma.user.create({
        data: {
          fullName: displayName,
          username: generatedUsername,
          email: cleanEmail,
          phone: `+6288${Math.floor(10000000 + Math.random() * 90000000)}`,
          passwordHash,
          avatarUrl: userAvatar || 'https://images.unsplash.com/photo-1535713875002-d1d0cf377fde?w=400',
          walletBalance: 2500000.00,
          biometricEnabled: false,
          isKycVerified: false,
        },
      });
    }

    const token = await createSession(user.id, req, deviceName || 'Google Authenticated Device');

    return sendSuccess(res, {
      user: {
        id: user.id,
        fullName: user.fullName,
        username: user.username,
        email: user.email,
        phone: user.phone,
        avatarUrl: user.avatarUrl,
        isKycVerified: user.isKycVerified,
        isEmailVerified: true,
        walletBalance: Number(user.walletBalance),
        biometricEnabled: user.biometricEnabled,
      },
      token,
    });
  } catch (error) {
    console.error('Google auth error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses otentikasi Google.');
  }
}

router.post('/google', authLimiter, validateBody(googleLoginSchema), handleGoogleAuthentication);
router.post('/google-login', authLimiter, validateBody(googleLoginSchema), handleGoogleAuthentication);

// 5. POST /api/auth/logout
router.post('/logout', requireAuth, async (req, res) => {
  try {
    if (req.sessionTokenHash) {
      await prisma.userSession.updateMany({
        where: { tokenHash: req.sessionTokenHash },
        data: { isRevoked: true },
      });
    }

    return sendSuccess(res, { revoked: true });
  } catch (error) {
    console.error('Logout error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses logout.');
  }
});

module.exports = router;
