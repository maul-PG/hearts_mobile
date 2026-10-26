const express = require('express');
const path = require('path');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { aiLimiter, visualSearchLimiter } = require('../middlewares/rateLimit.middleware');
const { analyzeOutfitImage, generateListingAi, stylistChatAi } = require('../config/gemini');
const { validateBody } = require('../middlewares/validate.middleware');
const { uploadSearch } = require('../middlewares/upload.middleware');
const { buildPriceEstimate, deriveStyleTags } = require('../services/pricing.service');
const { searchProductsByImage } = require('../services/visualSearch.service');

const router = express.Router();

const PRICING_CATALOG_SELECT = {
  id: true,
  title: true,
  category: true,
  size: true,
  conditionRating: true,
  priceIdr: true,
  styleTags: true,
};

const IMAGE_MIME_BY_EXTENSION = {
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.png': 'image/png',
  '.webp': 'image/webp',
};

// Dart's http package sends multipart files as application/octet-stream unless
// the caller overrides contentType. Infer the real image MIME from the filename
// so Gemini Vision accepts the upload.
function resolveImageMime(file) {
  if (file.mimetype && file.mimetype !== 'application/octet-stream') {
    return file.mimetype;
  }

  const extension = path.extname(file.originalname || '').toLowerCase();
  return IMAGE_MIME_BY_EXTENSION[extension] || 'image/jpeg';
}

// The global handler reports a 2MB ceiling for every upload; visual search
// accepts 5MB, so its size error is translated here.
function receiveSearchImage(req, res, next) {
  uploadSearch.single('image')(req, res, (error) => {
    if (!error) return next();
    if (error.code === 'LIMIT_FILE_SIZE') {
      return sendError(res, 400, 'FILE_TOO_LARGE', 'Ukuran foto maksimal 5MB.');
    }
    return sendError(res, 400, 'UPLOAD_ERROR', 'Gagal membaca foto yang diunggah.');
  });
}

async function loadPricingCatalog() {
  return prisma.product.findMany({
    where: { status: 'AVAILABLE' },
    select: PRICING_CATALOG_SELECT,
  });
}

const generateListingSchema = z.object({
  title: z.string().min(2, 'Judul produk wajib diisi'),
  category: z.string().min(1, 'Kategori wajib diisi'),
  size: z.string().min(1, 'Ukuran wajib diisi'),
  conditionRating: z.string().min(1, 'Rating kondisi wajib diisi'),
  brand: z.string().optional(),
});

const priceEstimateSchema = z.object({
  title: z.string().trim().min(2, 'Judul produk wajib diisi').max(150, 'Judul produk maksimal 150 karakter'),
  category: z.string().trim().min(1, 'Kategori wajib diisi'),
  size: z.string().trim().optional().default(''),
  conditionRating: z.string().trim().optional().default(''),
  brand: z.string().trim().optional(),
  styleTags: z.array(z.string().trim().min(1)).max(12, 'Maksimal 12 style tags').optional().default([]),
  excludeProductId: z.string().uuid('ID produk tidak valid').optional(),
});

const stylistHistoryItemSchema = z.object({
  role: z.enum(['user', 'assistant']),
  content: z.string().trim().min(1).max(1000, 'Riwayat chat terlalu panjang'),
});

const stylistChatSchema = z.object({
  message: z.string().trim().min(1, 'Pesan chat wajib diisi').max(500, 'Pesan chat maksimal 500 karakter'),
  history: z.array(stylistHistoryItemSchema).max(12, 'Riwayat chat maksimal 12 pesan').optional().default([]),
  excludeProductIds: z.array(z.string().trim().min(1)).max(6, 'Maksimal 6 produk yang dikecualikan').optional().default([]),
});

// 19. POST /api/ai/generate-listing
router.post('/generate-listing', requireAuth, aiLimiter, validateBody(generateListingSchema), async (req, res) => {
  try {
    const { title, category, size, conditionRating, brand } = req.body;

    const catalog = await loadPricingCatalog();
    const pricing = buildPriceEstimate(
      {
        id: null,
        title,
        category,
        size,
        conditionRating,
        styleTags: deriveStyleTags({ title, brand, category }),
      },
      catalog
    );

    const result = await generateListingAi({
      title,
      category,
      size,
      conditionRating,
      brand,
      pricing,
    });

    return sendSuccess(res, result);
  } catch (error) {
    console.error('POST /ai/generate-listing error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menghasilkan kurasi listing dengan AI.');
  }
});

// 21. POST /api/ai/price-estimate
router.post('/price-estimate', requireAuth, aiLimiter, validateBody(priceEstimateSchema), async (req, res) => {
  try {
    const { title, category, size, conditionRating, brand, styleTags, excludeProductId } = req.body;

    const catalog = await loadPricingCatalog();
    if (catalog.length < 3) {
      return sendError(res, 422, 'INSUFFICIENT_CATALOG', 'Katalog belum punya cukup produk untuk dijadikan pembanding.');
    }

    const tags = styleTags.length > 0 ? styleTags : deriveStyleTags({ title, brand, category });
    const pricing = buildPriceEstimate(
      {
        id: excludeProductId || null,
        title,
        category,
        size,
        conditionRating,
        styleTags: tags,
      },
      catalog
    );

    if (pricing.method === 'NO_DATA') {
      return sendError(res, 422, 'NO_PRICING_DATA', 'Belum ada data harga yang bisa dipakai sebagai pembanding.');
    }

    return sendSuccess(res, { ...pricing, usedTags: tags });
  } catch (error) {
    console.error('POST /ai/price-estimate error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menghitung estimasi harga.');
  }
});

// 20. POST /api/ai/stylist-chat
router.post('/stylist-chat', requireAuth, aiLimiter, validateBody(stylistChatSchema), async (req, res) => {
  try {
    const { message, history, excludeProductIds } = req.body;

    const availableProducts = await prisma.product.findMany({
      where: { status: 'AVAILABLE' },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        title: true,
        description: true,
        priceIdr: true,
        category: true,
        size: true,
        conditionRating: true,
        styleTags: true,
        imageUrl: true,
        createdAt: true,
      },
    });

    const result = await stylistChatAi({
      message,
      history,
      availableProducts,
      excludeProductIds,
    });

    return sendSuccess(res, result);
  } catch (error) {
    console.error('POST /ai/stylist-chat error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses rekomendasi stylist AI.');
  }
});

// 22. POST /api/ai/visual-search
router.post(
  '/visual-search',
  requireAuth,
  visualSearchLimiter,
  receiveSearchImage,
  async (req, res) => {
    try {
      if (!req.file || !req.file.buffer) {
        return sendError(res, 400, 'IMAGE_REQUIRED', 'Unggah foto produk yang ingin dicari.');
      }

      const mimeType = resolveImageMime(req.file);
      const result = await searchProductsByImage({
        buffer: req.file.buffer,
        mimeType,
        limit: req.body?.limit,
      });

      if (result.matches.length === 0) {
        return sendError(
          res,
          404,
          'NO_VISUAL_MATCH',
          'Belum ada produk di katalog yang mirip dengan foto ini.'
        );
      }

      const analysis = await analyzeOutfitImage({
        imageBuffer: req.file.buffer,
        mimeType,
      });

      return sendSuccess(res, { ...result, analysis });
    } catch (error) {
      console.error('POST /ai/visual-search error:', error);
      if (/GEMINI_NOT_CONFIGURED/.test(error.message)) {
        return sendError(res, 503, 'AI_UNAVAILABLE', 'Mesin pencarian visual belum dikonfigurasi.');
      }
      if (/ENOENT|index_unreadable/i.test(error.message)) {
        return sendError(res, 503, 'INDEX_MISSING', 'Indeks visual belum dibangun di server ini.');
      }
      return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mencari produk dari foto.');
    }
  }
);

module.exports = router;
