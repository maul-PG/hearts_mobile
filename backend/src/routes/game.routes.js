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
  score: z.number().int('Skor harus berupa bilangan bulat').optional(),
  rarityTier: z.enum(['COMMON', 'RARE', 'GRAIL']).optional(),
});

const styleRewardSchema = z.object({
  gameSessionId: z.string().uuid('Format gameSessionId tidak valid').optional(),
  score: z.number().int('Skor harus berupa bilangan bulat').min(0).max(2000).optional(),
});

// Helper for Asia/Jakarta date string (YYYY-MM-DD)
function getTodayWib() {
  return new Intl.DateTimeFormat('en-CA', { timeZone: 'Asia/Jakarta' }).format(new Date());
}

// 20. GET /api/game/status (Check daily 1 ticket quota)
router.get('/status', requireAuth, async (req, res) => {
  try {
    const todayWib = getTodayWib();
    const todayClaim = await prisma.gameReward.findFirst({
      where: {
        userId: req.user.id,
        claimedDayWib: todayWib,
      },
    });

    return sendSuccess(res, {
      canPlayToday: !todayClaim,
      todayWib,
      todayClaim: todayClaim
        ? {
            voucherCode: todayClaim.voucherCode,
            discountAmount: Number(todayClaim.discountAmount),
            score: todayClaim.score,
            playedAt: todayClaim.playedAt,
          }
        : null,
    });
  } catch (error) {
    console.error('GET /game/status error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat status tiket game.');
  }
});

// 20b. GET /api/game/vouchers (unclaimed vouchers for checkout)
router.get('/vouchers', requireAuth, async (req, res) => {
  try {
    const rewards = await prisma.gameReward.findMany({
      where: { userId: req.user.id, isClaimed: false },
      orderBy: { playedAt: 'desc' },
      take: 50,
    });

    return sendSuccess(res, {
      vouchers: rewards.map((reward) => {
        const code = reward.voucherCode;
        const tier = code.startsWith('GRAIL')
          ? 'GRAIL'
          : code.startsWith('RARE')
            ? 'RARE'
            : code.startsWith('STYLE')
              ? 'STYLE'
              : 'COMMON';
        return {
          id: reward.id,
          voucherCode: code,
          discountAmount: Number(reward.discountAmount),
          rarityTier: tier,
          score: reward.score,
          playedAt: reward.playedAt,
        };
      }),
    });
  } catch (error) {
    console.error('GET /game/vouchers error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat voucher.');
  }
});

// 21. POST /api/game/start
router.post('/start', requireAuth, async (req, res) => {
  try {
    const todayWib = getTodayWib();
    const existingReward = await prisma.gameReward.findFirst({
      where: {
        userId: req.user.id,
        claimedDayWib: todayWib,
      },
    });

    if (existingReward) {
      return sendError(res, 429, 'DAILY_TICKET_EXHAUSTED', 'Tiket harian Mystery Vault (1 tiket/hari WIB) Anda sudah digunakan. Silakan kembali lagi besok!');
    }

    const now = new Date();
    const expiresAt = new Date(now.getTime() + 180 * 1000); // 180 seconds expiry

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
      dailyTicketAvailable: true,
    }, 201);
  } catch (error) {
    console.error('POST /game/start error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memulai sesi permainan.');
  }
});

// 22. POST /api/game/claim-reward
router.post('/claim-reward', requireAuth, validateBody(claimRewardSchema), async (req, res) => {
  try {
    const { gameSessionId, score, rarityTier } = req.body;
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

      // 2. Duration check (min 3 seconds anti-exploit check)
      const durationMs = now.getTime() - new Date(session.startedAt).getTime();
      if (durationMs < 3000) {
        throw new ApiError(400, 'INVALID_GAME_DURATION', 'Durasi bermain terlalu singkat untuk klaim voucher.');
      }

      // 3. Daily limit check (max 1 claim per day WIB - FR-34)
      const todayWib = getTodayWib();
      const dailyCount = await tx.gameReward.count({
        where: {
          userId: req.user.id,
          claimedDayWib: todayWib,
        },
      });

      if (dailyCount >= 1) {
        throw new ApiError(429, 'DAILY_VOUCHER_LIMIT_REACHED', 'Batas maksimal harian klaim voucher game (1 tiket per hari WIB) telah tercapai.');
      }

      // 4. Determine rarity tier and discount amount (FR-32 & FR-33)
      let tier = rarityTier;
      if (!tier) {
        if (score !== undefined) {
          tier = score >= 400 ? 'GRAIL' : score >= 250 ? 'RARE' : 'COMMON';
        } else {
          // Weighted random fallback: 60% COMMON, 30% RARE, 10% GRAIL
          const rand = Math.random();
          tier = rand < 0.60 ? 'COMMON' : rand < 0.90 ? 'RARE' : 'GRAIL';
        }
      }

      let discountAmount = 10000;
      let finalScore = score ?? (tier === 'GRAIL' ? 500 : tier === 'RARE' ? 300 : 150);
      const voucherSuffix = crypto.randomBytes(3).toString('hex').toUpperCase();
      let voucherCode = '';

      if (tier === 'GRAIL') {
        discountAmount = 50000; // 25% discount cap
        voucherCode = `GRAIL-25PCT-${voucherSuffix}`;
      } else if (tier === 'RARE') {
        discountAmount = 25000; // Voucher 25k + Free Ongkir
        voucherCode = `RARE-25K-${voucherSuffix}`;
      } else {
        discountAmount = 10000; // Voucher 10k
        voucherCode = `COMMON-10K-${voucherSuffix}`;
      }

      // 5. Mark session used & create GameReward
      await tx.gameSession.update({
        where: { id: session.id },
        data: { isUsed: true },
      });

      const reward = await tx.gameReward.create({
        data: {
          userId: req.user.id,
          score: finalScore,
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
          rarityTier: tier,
          badge: tier === 'GRAIL' ? 'Grail Hunter' : null,
          freeShipping: tier === 'RARE',
          perks: tier === 'GRAIL'
            ? 'Diskon 25% + Badge Profil "Grail Hunter"'
            : tier === 'RARE'
              ? 'Voucher Rp 25.000 + Kupon Bebas Ongkir'
              : 'Voucher Diskon Rp 10.000',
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

router.post('/style-reward', requireAuth, validateBody(styleRewardSchema), async (req, res) => {
  try {
    const todayWib = getTodayWib();
    const existing = await prisma.gameReward.findFirst({ where: { userId: req.user.id, claimedDayWib: todayWib } });
    // Idempotent: once today's reward exists, return it without creating new value.
    if (existing) {
      return sendSuccess(res, {
        reward: {
          id: existing.id,
          voucherCode: existing.voucherCode,
          discountAmount: Number(existing.discountAmount),
          claimedDayWib: existing.claimedDayWib,
          score: existing.score,
          rarityTier: 'STYLE',
        },
        alreadyClaimed: true,
      });
    }

    const { gameSessionId, score } = req.body;
    if (!gameSessionId) {
      return sendError(res, 400, 'GAME_SESSION_REQUIRED', 'Sesi permainan wajib disertakan untuk klaim reward Style Studio.');
    }

    const now = new Date();
    const result = await prisma.$transaction(async (tx) => {
      const session = await tx.gameSession.findUnique({ where: { id: gameSessionId } });
      if (!session || session.userId !== req.user.id || session.isUsed) {
        throw new ApiError(400, 'INVALID_SESSION', 'Sesi permainan tidak valid atau sudah pernah digunakan.');
      }
      if (now > session.expiresAt) {
        throw new ApiError(400, 'SESSION_EXPIRED', 'Sesi permainan telah kedaluwarsa.');
      }

      const durationMs = now.getTime() - new Date(session.startedAt).getTime();
      if (durationMs < 3000) {
        throw new ApiError(400, 'INVALID_GAME_DURATION', 'Durasi bermain terlalu singkat untuk klaim voucher.');
      }

      const dailyCount = await tx.gameReward.count({
        where: { userId: req.user.id, claimedDayWib: todayWib },
      });
      if (dailyCount >= 1) {
        throw new ApiError(429, 'DAILY_VOUCHER_LIMIT_REACHED', 'Batas maksimal harian klaim voucher game (1 tiket per hari WIB) telah tercapai.');
      }

      const safeScore = Math.max(0, Math.min(Number(score) || 0, 2000));
      await tx.gameSession.update({ where: { id: session.id }, data: { isUsed: true } });

      const suffix = crypto.randomBytes(3).toString('hex').toUpperCase();
      return tx.gameReward.create({
        data: {
          userId: req.user.id,
          score: safeScore,
          voucherCode: `STYLE-10K-${suffix}`,
          discountAmount: 10000,
          isClaimed: false,
          claimedDayWib: todayWib,
        },
      });
    });

    return sendSuccess(res, {
      reward: {
        id: result.id,
        voucherCode: result.voucherCode,
        discountAmount: Number(result.discountAmount),
        claimedDayWib: result.claimedDayWib,
        score: result.score,
        rarityTier: 'STYLE',
      },
    }, 201);
  } catch (error) {
    if (error instanceof ApiError) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /game/style-reward error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyimpan reward Style Studio.');
  }
});

module.exports = router;
