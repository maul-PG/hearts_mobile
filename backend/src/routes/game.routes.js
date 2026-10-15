const express = require('express');
const crypto = require('crypto');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError, ApiError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();

const claimRewardSchema = z.object({
  gameSessionId: z.string().uuid('Format gameSessionId tidak valid'),
  score: z.number().int('Skor harus berupa bilangan bulat'),
});

// Helper for Asia/Jakarta date string (YYYY-MM-DD)
function getTodayWib() {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Jakarta' }).format(new Date());
}

// 21. POST /api/game/start
router.post('/start', requireAuth, async (req, res) => {
  try {
    const now = new Date();
    const expiresAt = new Date(now.getTime() + 120 * 1000); // 120 seconds expiry

    const session = await prisma.gameSession.create({
      data: {
        userId: req.user.id,
        startedAt: now,
        expiresAt,
        isUsed: false,
      },
    });

    return sendSuccess(res, {
      gameSessionId: session.id,
      expiresAt: session.expiresAt,
    }, 201);
  } catch (error) {
    console.error('POST /game/start error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memulai sesi permainan.');
  }
});

// 22. POST /api/game/claim-reward
router.post('/claim-reward', requireAuth, validateBody(claimRewardSchema), async (req, res) => {
  try {
    const { gameSessionId, score } = req.body;
    const now = new Date();

    const result = await prisma.$transaction(async (tx) => {
      // 1. Session check
      const session = await tx.gameSession.findUnique({
        where: { id: gameSessionId },
      });

      if (!session || session.userId !== req.user.id || session.isUsed) {
        throw new ApiError(400, 'INVALID_SESSION', 'Sesi permainan tidak valid atau sudah pernah digunakan.');
      }

      if (now > session.expiresAt) {
        throw new ApiError(400, 'SESSION_EXPIRED', 'Sesi permainan telah kedaluwarsa.');
      }

      // 2. Duration check (min 25 seconds for a 30s game)
      const durationMs = now.getTime() - new Date(session.startedAt).getTime();
      if (durationMs < 25000) {
        throw new ApiError(400, 'INVALID_GAME_DURATION', 'Durasi bermain terlalu singkat untuk klaim voucher. Minimal 25 detik.');
      }

      // 3. Score cap check (100 <= score <= 600)
      if (score < 100 || score > 600) {
        throw new ApiError(400, 'IMPOSSIBLE_SCORE', 'Skor tidak memenuhi kualifikasi reward (wajib antara 100 dan 600 poin).');
      }

      // 4. Daily limit check (max 3 claims per day WIB)
      const todayWib = getTodayWib();
      const dailyCount = await tx.gameReward.count({
        where: {
          userId: req.user.id,
          claimedDayWib: todayWib,
        },
      });

      if (dailyCount >= 3) {
        throw new ApiError(429, 'DAILY_VOUCHER_LIMIT_REACHED', 'Batas maksimal harian klaim voucher game (3x per hari) telah tercapai.');
      }

      // 5. Calculate discount amount based on score
      let discountAmount = 15000;
      if (score >= 400) {
        discountAmount = 50000;
      } else if (score >= 250) {
        discountAmount = 25000;
      }

      const voucherSuffix = crypto.randomBytes(3).toString('hex').toUpperCase();
      const voucherCode = `THRIFT-${Math.round(discountAmount / 1000)}K-${voucherSuffix}`;

      // 6. Mark session used & create GameReward
      await tx.gameSession.update({
        where: { id: session.id },
        data: { isUsed: true },
      });

      const reward = await tx.gameReward.create({
        data: {
          userId: req.user.id,
          score,
          voucherCode,
          discountAmount,
          isClaimed: false,
          claimedDayWib: todayWib,
          playedAt: now,
        },
      });

      return {
        reward: {
          id: reward.id,
          voucherCode: reward.voucherCode,
          discountAmount: Number(reward.discountAmount),
          claimedDayWib: reward.claimedDayWib,
          score: reward.score,
        },
      };
    });

    return sendSuccess(res, result, 201);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /game/claim-reward error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengklaim voucher permainan.');
  }
});

module.exports = router;
