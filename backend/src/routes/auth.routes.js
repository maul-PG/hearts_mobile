const express = require('express');
const bcrypt = require('bcrypt');
const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { authLimiter } = require('../middlewares/rateLimit.middleware');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();
const JWT_SECRET = process.env.JWT_SECRET || 'replace-with-64-char-random-hex-secret-for-hearts-collective';
const JWT_EXPIRES_IN = process.env.JWT_EXPIRES_IN || '7d';

const registerSchema = z.object({
  fullName: z.string().min(2, 'Nama lengkap minimal 2 karakter').max(120),
  username: z.string().min(3, 'Username minimal 3 karakter').max(60).regex(/^[a-zA-Z0-9_]+$/, 'Username hanya boleh huruf, angka, dan underscore'),
  email: z.string().email('Format email tidak valid').max(120),
  password: z.string().min(6, 'Password minimal 6 karakter'),
});

const loginSchema = z.object({
  identifier: z.string().min(1, 'Email atau username wajib diisi'),
  password: z.string().min(1, 'Password wajib diisi'),
  deviceName: z.string().optional(),
});

/**
 * Helper to create session token & record
 */
async function createSession(userId, req, deviceName = null) {
  const token = jwt.sign({ userId }, JWT_SECRET, { expiresIn: JWT_EXPIRES_IN });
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

// 1. POST /api/auth/register
router.post('/register', authLimiter, validateBody(registerSchema), async (req, res) => {
  try {
    const { fullName, username, email, password } = req.body;

    const existingUser = await prisma.user.findFirst({
      where: {
        OR: [
          { email: email.toLowerCase() },
          { username: username.toLowerCase() },
        ],
      },
    });

    if (existingUser) {
      if (existingUser.email.toLowerCase() === email.toLowerCase()) {
        return sendError(res, 409, 'USER_EXISTS', 'Email ini sudah terdaftar. Silakan gunakan email lain atau login.');
      }
      return sendError(res, 409, 'USER_EXISTS', 'Username ini sudah digunakan. Silakan pilih username lain.');
    }

    const passwordHash = await bcrypt.hash(password, 10);

    const newUser = await prisma.user.create({
      data: {
        fullName,
        username: username.toLowerCase(),
        email: email.toLowerCase(),
        passwordHash,
        walletBalance: 0.00,
        biometricEnabled: false,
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
          walletBalance: Number(newUser.walletBalance),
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
        avatarUrl: user.avatarUrl,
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

// 3. POST /api/auth/logout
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
