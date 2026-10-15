const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { aiLimiter } = require('../middlewares/rateLimit.middleware');
const { generateListingAi, stylistChatAi } = require('../config/gemini');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();

const generateListingSchema = z.object({
  title: z.string().min(2, 'Judul produk wajib diisi'),
  category: z.string().min(1, 'Kategori wajib diisi'),
  size: z.string().min(1, 'Ukuran wajib diisi'),
  conditionRating: z.string().min(1, 'Rating kondisi wajib diisi'),
  brand: z.string().optional(),
});

const stylistChatSchema = z.object({
  message: z.string().min(1, 'Pesan chat wajib diisi'),
});

// 19. POST /api/ai/generate-listing
router.post('/generate-listing', requireAuth, aiLimiter, validateBody(generateListingSchema), async (req, res) => {
  try {
    const { title, category, size, conditionRating, brand } = req.body;

    const result = await generateListingAi({
      title,
      category,
      size,
      conditionRating,
      brand,
    });

    return sendSuccess(res, result);
  } catch (error) {
    console.error('POST /ai/generate-listing error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menghasilkan kurasi listing dengan AI.');
  }
});

// 20. POST /api/ai/stylist-chat
router.post('/stylist-chat', requireAuth, aiLimiter, validateBody(stylistChatSchema), async (req, res) => {
  try {
    const { message } = req.body;

    const availableProducts = await prisma.product.findMany({
      where: { status: 'AVAILABLE' },
      take: 10,
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        title: true,
        priceIdr: true,
        category: true,
        imageUrl: true,
      },
    });

    const result = await stylistChatAi({
      message,
      availableProducts,
    });

    return sendSuccess(res, result);
  } catch (error) {
    console.error('POST /ai/stylist-chat error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses rekomendasi stylist AI.');
  }
});

module.exports = router;
