const jwt = require('jsonwebtoken');
const crypto = require('crypto');
const prisma = require('../config/prisma');
const { sendError } = require('../utils/response.util');

const JWT_SECRET = process.env.JWT_SECRET || 'replace-with-64-char-random-hex-secret-for-hearts-collective';

async function requireAuth(req, res, next) {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return sendError(res, 401, 'UNAUTHORIZED', 'Autentikasi diperlukan. Token tidak ditemukan.');
    }

    const token = authHeader.split(' ')[1];
    if (!token) {
      return sendError(res, 401, 'UNAUTHORIZED', 'Format Bearer token tidak valid.');
    }

    // 1. Verify JWT Signature
    let decoded;
    try {
      decoded = jwt.verify(token, JWT_SECRET);
    } catch (err) {
      return sendError(res, 401, 'INVALID_TOKEN', 'Token tidak valid atau telah kedaluwarsa.');
    }

    // 2. Hash raw token with SHA-256 (Never store/compare raw token in DB)
    const tokenHash = crypto.createHash('sha256').update(token).digest('hex');

    // 3. Verify session in user_sessions table
    const session = await prisma.userSession.findUnique({
      where: { tokenHash },
    });

    if (!session || session.isRevoked || new Date(session.expiresAt) < new Date()) {
      return sendError(res, 401, 'SESSION_REVOKED', 'Sesi login telah dicabut atau kedaluwarsa. Silakan login kembali.');
    }

    // 4. Load full user record
    const user = await prisma.user.findUnique({
      where: { id: decoded.userId },
    });

    if (!user) {
      return sendError(res, 401, 'USER_NOT_FOUND', 'Akun pengguna tidak ditemukan.');
    }

    req.user = user;
    req.sessionTokenHash = tokenHash;
    req.token = token;
    next();
  } catch (error) {
    console.error('requireAuth error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Terjadi kesalahan sistem saat memverifikasi sesi.');
  }
}

function requireAdmin(req, res, next) {
  if (!req.user) {
    return sendError(res, 401, 'UNAUTHORIZED', 'Autentikasi diperlukan.');
  }

  if (req.user.role !== 'ADMIN') {
    return sendError(res, 403, 'FORBIDDEN_ADMIN', 'Akses ditolak. Endpoint ini khusus administrator.');
  }

  next();
}

module.exports = {
  requireAuth,
  requireAdmin,
};
