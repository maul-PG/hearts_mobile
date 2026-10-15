const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();

const feedbackItemSchema = z.object({
  clientId: z.string().uuid('Format clientId harus UUID v4'),
  studentName: z.string().min(1, 'Nama mahasiswa wajib diisi').max(120),
  studentNim: z.string().min(1, 'NIM mahasiswa wajib diisi').max(30),
  impressionText: z.string().min(1, 'Kesan wajib diisi'),
  suggestionText: z.string().min(1, 'Saran wajib diisi'),
  rating: z.number().int().min(1).max(5),
  updatedAt: z.string().datetime('Format updatedAt harus ISO-8601 UTC'),
});

const syncSchema = z.object({
  items: z.array(feedbackItemSchema),
});

// 23. GET /api/pam-feedback
router.get('/', requireAuth, async (req, res) => {
  try {
    const feedbacks = await prisma.pamFeedback.findMany({
      orderBy: { updatedAt: 'desc' },
      include: {
        user: {
          select: { id: true, username: true, fullName: true, avatarUrl: true },
        },
      },
    });

    return sendSuccess(res, { feedbacks });
  } catch (error) {
    console.error('GET /pam-feedback error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat evaluasi PAM.');
  }
});

// 24. POST /api/pam-feedback/sync (Last-Write-Wins Idempotent Sync)
router.post('/sync', requireAuth, validateBody(syncSchema), async (req, res) => {
  try {
    const { items } = req.body;
    let syncedCount = 0;

    for (const item of items) {
      const existing = await prisma.pamFeedback.findUnique({
        where: { clientId: item.clientId },
      });

      const incomingDate = new Date(item.updatedAt);

      if (!existing) {
        await prisma.pamFeedback.create({
          data: {
            clientId: item.clientId,
            userId: req.user.id,
            studentName: item.studentName,
            studentNim: item.studentNim,
            impressionText: item.impressionText,
            suggestionText: item.suggestionText,
            rating: item.rating,
            updatedAt: incomingDate,
          },
        });
        syncedCount++;
      } else if (incomingDate > new Date(existing.updatedAt)) {
        // Last-Write-Wins: Update only if incoming timestamp is newer
        await prisma.pamFeedback.update({
          where: { clientId: item.clientId },
          data: {
            studentName: item.studentName,
            studentNim: item.studentNim,
            impressionText: item.impressionText,
            suggestionText: item.suggestionText,
            rating: item.rating,
            updatedAt: incomingDate,
          },
        });
        syncedCount++;
      }
    }

    const allFeedbacks = await prisma.pamFeedback.findMany({
      orderBy: { updatedAt: 'desc' },
    });

    return sendSuccess(res, {
      syncedCount,
      feedbacks: allFeedbacks,
    });
  } catch (error) {
    console.error('POST /pam-feedback/sync error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyinkronkan data evaluasi PAM.');
  }
});

module.exports = router;
