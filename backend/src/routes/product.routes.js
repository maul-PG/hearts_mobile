const express = require('express');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const upload = require('../middlewares/upload.middleware');
const { calculateDistanceKm } = require('../utils/haversine.util');
const { createGenesisBlockData } = require('../utils/blockchain.util');
const { validateBody } = require('../middlewares/validate.middleware');

const router = express.Router();

const relistSchema = z.object({
  priceIdr: z.number().positive('Harga harus lebih dari 0'),
  conditionRating: z.string().min(1, 'Rating kondisi wajib diisi'),
  description: z.string().optional(),
});

const syncCartSchema = z.object({
  productIds: z.array(z.string().uuid()),
});

// 8. GET /api/products
router.get('/', async (req, res) => {
  try {
    const { search, category, size, sort, lat, lng } = req.query;

    const where = {};

    if (category && category !== 'All') {
      where.category = category;
    }

    if (size && size !== 'All') {
      where.size = size;
    }

    if (search && search.trim() !== '') {
      where.OR = [
        { title: { contains: search.trim(), mode: 'insensitive' } },
        { description: { contains: search.trim(), mode: 'insensitive' } },
        { styleTags: { has: search.trim() } },
      ];
    }

    let orderBy = { createdAt: 'desc' };
    if (sort === 'cheapest') {
      orderBy = { priceIdr: 'asc' };
    } else if (sort === 'latest') {
      orderBy = { createdAt: 'desc' };
    }

    const products = await prisma.product.findMany({
      where,
      orderBy,
      include: {
        seller: {
          select: {
            id: true,
            username: true,
            avatarUrl: true,
          },
        },
      },
    });

    const userLat = lat ? parseFloat(lat) : null;
    const userLng = lng ? parseFloat(lng) : null;

    let formatted = products.map((p) => {
      let distanceKm = null;
      if (userLat !== null && userLng !== null && p.latitude && p.longitude) {
        distanceKm = calculateDistanceKm(userLat, userLng, p.latitude, p.longitude);
      }

      return {
        id: p.id,
        title: p.title,
        priceIdr: Number(p.priceIdr),
        category: p.category,
        size: p.size,
        conditionRating: p.conditionRating,
        imageUrl: p.imageUrl,
        styleTags: p.styleTags,
        isTimedDrop: p.isTimedDrop,
        dropTimeUtc: p.dropTimeUtc,
        status: p.status,
        distanceKm,
        seller: p.seller,
        createdAt: p.createdAt,
      };
    });

    if (sort === 'nearest' && userLat !== null && userLng !== null) {
      formatted.sort((a, b) => {
        if (a.distanceKm === null) return 1;
        if (b.distanceKm === null) return -1;
        return a.distanceKm - b.distanceKm;
      });
    }

    return sendSuccess(res, {
      serverTimeUtc: new Date().toISOString(),
      products: formatted,
    });
  } catch (error) {
    console.error('GET /products error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat katalog produk.');
  }
});

// 9. GET /api/products/random-roulette
router.get('/random-roulette', requireAuth, async (req, res) => {
  try {
    const now = new Date();
    const availableProducts = await prisma.product.findMany({
      where: {
        status: 'AVAILABLE',
        OR: [
          { isTimedDrop: false },
          { isTimedDrop: true, dropTimeUtc: { lte: now } },
        ],
      },
      include: {
        seller: {
          select: {
            id: true,
            username: true,
            avatarUrl: true,
          },
        },
      },
    });

    if (availableProducts.length === 0) {
      return sendError(res, 404, 'NO_AVAILABLE_PRODUCT', 'Tidak ada produk yang tersedia untuk Roulette saat ini.');
    }

    const randomIndex = Math.floor(Math.random() * availableProducts.length);
    const chosen = availableProducts[randomIndex];

    return sendSuccess(res, {
      product: {
        id: chosen.id,
        title: chosen.title,
        description: chosen.description,
        priceIdr: Number(chosen.priceIdr),
        category: chosen.category,
        size: chosen.size,
        conditionRating: chosen.conditionRating,
        imageUrl: chosen.imageUrl,
        styleTags: chosen.styleTags,
        isTimedDrop: chosen.isTimedDrop,
        dropTimeUtc: chosen.dropTimeUtc,
        status: chosen.status,
        seller: chosen.seller,
      },
    });
  } catch (error) {
    console.error('GET /products/random-roulette error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memproses Shake Roulette.');
  }
});

// 10. GET /api/products/:id
router.get('/:id', async (req, res) => {
  try {
    const { id } = req.params;

    const product = await prisma.product.findUnique({
      where: { id },
      include: {
        seller: {
          select: {
            id: true,
            username: true,
            fullName: true,
            avatarUrl: true,
            latitude: true,
            longitude: true,
          },
        },
        blockchain: {
          orderBy: { blockIndex: 'asc' },
        },
      },
    });

    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan.');
    }

    return sendSuccess(res, {
      product: {
        ...product,
        priceIdr: Number(product.priceIdr),
        blockchain: product.blockchain.map((b) => ({
          ...b,
          priceIdr: Number(b.priceIdr),
        })),
      },
    });
  } catch (error) {
    console.error('GET /products/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat detail produk.');
  }
});

// 11. POST /api/products
router.post('/', requireAuth, upload.single('image'), async (req, res) => {
  try {
    const {
      title,
      description,
      category,
      size,
      conditionRating,
      priceIdr,
      styleTags,
      isTimedDrop,
      dropTimeUtc,
      latitude,
      longitude,
    } = req.body;

    if (!title || !description || !category || !size || !conditionRating || !priceIdr) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Semua field produk wajib diisi.');
    }

    let parsedTags = [];
    if (typeof styleTags === 'string') {
      try {
        parsedTags = JSON.parse(styleTags);
      } catch (e) {
        parsedTags = styleTags.split(',').map((t) => t.trim());
      }
    } else if (Array.isArray(styleTags)) {
      parsedTags = styleTags;
    }

    const imageUrl = req.file
      ? `/uploads/${req.file.filename}`
      : req.body.imageUrl || 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800';

    const numericPrice = parseFloat(priceIdr);
    if (isNaN(numericPrice) || numericPrice <= 0) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Harga produk tidak valid.');
    }

    const isDrop = isTimedDrop === 'true' || isTimedDrop === true;
    const dropTime = isDrop && dropTimeUtc ? new Date(dropTimeUtc) : null;

    const result = await prisma.$transaction(async (tx) => {
      const createdProduct = await tx.product.create({
        data: {
          sellerId: req.user.id,
          title: title.trim(),
          description: description.trim(),
          category,
          size,
          conditionRating,
          priceIdr: numericPrice,
          imageUrl,
          styleTags: parsedTags,
          isTimedDrop: isDrop,
          dropTimeUtc: dropTime,
          latitude: latitude ? parseFloat(latitude) : req.user.latitude,
          longitude: longitude ? parseFloat(longitude) : req.user.longitude,
          status: 'AVAILABLE',
        },
      });

      const genesisBlockData = createGenesisBlockData({
        productId: createdProduct.id,
        sellerId: req.user.id,
        priceIdr: numericPrice,
        conditionSnapshot: conditionRating,
      });

      const genesisBlock = await tx.blockchainLedger.create({
        data: genesisBlockData,
      });

      return {
        product: {
          ...createdProduct,
          priceIdr: Number(createdProduct.priceIdr),
        },
        genesisBlock: {
          blockIndex: genesisBlock.blockIndex,
          currentHash: genesisBlock.currentHash,
          timestamp: genesisBlock.timestamp,
        },
      };
    });

    return sendSuccess(res, result, 201);
  } catch (error) {
    console.error('POST /products error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mempublikasikan produk baru.');
  }
});

// 12. POST /api/products/:id/relist
router.post('/:id/relist', requireAuth, validateBody(relistSchema), async (req, res) => {
  try {
    const { id } = req.params;
    const { priceIdr, conditionRating, description } = req.body;

    const product = await prisma.product.findUnique({
      where: { id },
    });

    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan.');
    }

    if (product.status !== 'SOLD') {
      return sendError(res, 409, 'ALREADY_ACTIVE', 'Hanya produk yang berstatus SOLD yang dapat direlist.');
    }

    // Verify caller is the buyer of the last COMPLETED order for this product
    const lastCompletedOrder = await prisma.order.findFirst({
      where: {
        productId: id,
        status: 'COMPLETED',
      },
      orderBy: { completedAt: 'desc' },
    });

    if (!lastCompletedOrder || lastCompletedOrder.buyerId !== req.user.id) {
      return sendError(res, 403, 'NOT_LAST_BUYER', 'Hanya pembeli terakhir yang berhak menjual kembali produk ini.');
    }

    const updatedProduct = await prisma.product.update({
      where: { id },
      data: {
        sellerId: req.user.id,
        priceIdr: Number(priceIdr),
        conditionRating,
        description: description ? description.trim() : product.description,
        isTimedDrop: false,
        dropTimeUtc: null,
        status: 'AVAILABLE',
      },
    });

    return sendSuccess(res, {
      product: {
        id: updatedProduct.id,
        status: updatedProduct.status,
        sellerId: updatedProduct.sellerId,
        priceIdr: Number(updatedProduct.priceIdr),
      },
    });
  } catch (error) {
    console.error('POST /products/:id/relist error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mere-list produk.');
  }
});

// 13. POST /api/products/sync-cart
router.post('/sync-cart', requireAuth, validateBody(syncCartSchema), async (req, res) => {
  try {
    const { productIds } = req.body;

    const products = await prisma.product.findMany({
      where: { id: { in: productIds } },
      select: { id: true, status: true },
    });

    const statusMap = {};
    for (const pid of productIds) {
      const found = products.find((p) => p.id === pid);
      statusMap[pid] = found ? found.status : 'NOT_FOUND';
    }

    return sendSuccess(res, { statuses: statusMap });
  } catch (error) {
    console.error('POST /products/sync-cart error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menyinkronkan status keranjang.');
  }
});

module.exports = router;
