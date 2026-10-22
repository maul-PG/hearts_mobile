const express = require('express');
const multer = require('multer');
const { z } = require('zod');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { requireAuth } = require('../middlewares/auth.middleware');
const { upload } = require('../middlewares/upload.middleware');
const { calculateDistanceKm } = require('../utils/haversine.util');
const { createGenesisBlockData } = require('../utils/blockchain.util');
const { validateBody } = require('../middlewares/validate.middleware');
const { isValidSizeForCategory } = require('../constants/productSizes');
const { resubmitAuction } = require('../services/auction.service');

const router = express.Router();

const BLOCKING_AUCTION_STATUSES = ['PENDING', 'SCHEDULED', 'ACTIVE', 'PENDING_PAYMENT'];
const requestAuctionSchema = z.object({
  proposedStartPrice: z.number().positive(),
  note: z.string().max(255).optional(),
});

async function findBlockingAuction(productId) {
  const auction = await prisma.auction.findUnique({
    where: { productId },
    select: { id: true, status: true },
  });
  return auction && BLOCKING_AUCTION_STATUSES.includes(auction.status) ? auction : null;
}

const uploadListingImages = (req, res, next) => {
  upload.fields([
    { name: 'images', maxCount: 5 },
    { name: 'image', maxCount: 1 },
  ])(req, res, (err) => {
    if (err) {
      if (err instanceof multer.MulterError && err.code === 'LIMIT_UNEXPECTED_FILE') {
        return sendError(res, 400, 'UPLOAD_LIMIT_EXCEEDED', 'Maksimal 5 foto yang diperbolehkan.');
      }
      return sendError(res, 400, 'UPLOAD_ERROR', err.message || 'Gagal mengupload gambar.');
    }
    next();
  });
};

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
    const { search, category, size, sort, lat, lng, status } = req.query;

    const where = {};

    if (status === 'ALL') {
      // no status filter, display all products
    } else if (status) {
      where.status = status;
    } else {
      where.status = 'AVAILABLE';
    }

    if (category && category !== 'All') {
      where.category = category;
    }

    if (size && size !== 'All') {
      where.size = size;
    }

    if (search && search.trim() !== '') {
      // Pencarian multi-kata: setiap kata WAJIB muncul (urutan bebas) di
      // title / description / styleTags supaya hasil benar-benar "sesuai".
      const tokens = search.trim().split(/\s+/).filter(Boolean);
      where.AND = tokens.map((token) => ({
        OR: [
          { title: { contains: token, mode: 'insensitive' } },
          { description: { contains: token, mode: 'insensitive' } },
          { styleTags: { has: token } },
        ],
      }));
    }

    where.AND = [
      ...(Array.isArray(where.AND) ? where.AND : []),
      {
        OR: [
          { auction: { is: null } },
          {
            auction: {
              is: {
                status: { notIn: ['PENDING', 'SCHEDULED', 'ACTIVE', 'PENDING_PAYMENT'] },
              },
            },
          },
        ],
      },
    ];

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
            fullName: true,
            avatarUrl: true,
            isKycVerified: true,
            isVacationMode: true,
            vacationMessage: true,
          },
        },
        auction: {
          select: {
            id: true,
            status: true,
            proposedStartPrice: true,
            rejectionCode: true,
            reviewNote: true,
            resubmitCount: true,
            startingPriceIdr: true,
            bidIncrementIdr: true,
            startsAtUtc: true,
            endsAtUtc: true,
            currentBidIdr: true,
            heldAmountIdr: true,
            winningBidIdr: true,
            paymentDeadlineUtc: true,
            paymentDefaultedAt: true,
            antiSnipingExtensions: true,
            _count: { select: { bids: true } },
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
        imageUrls: (p.imageUrls && p.imageUrls.length > 0) ? p.imageUrls : [p.imageUrl],
        styleTags: p.styleTags,
        isTimedDrop: p.isTimedDrop,
        isRare: p.isRare,
        dropTimeUtc: p.dropTimeUtc,
        status: p.status,
        distanceKm,
        seller: p.seller,
        auction: p.auction
          ? {
              ...p.auction,
              startingPriceIdr: p.auction.startingPriceIdr ? Number(p.auction.startingPriceIdr) : null,
              bidIncrementIdr: p.auction.bidIncrementIdr ? Number(p.auction.bidIncrementIdr) : null,
              currentBidIdr: p.auction.currentBidIdr ? Number(p.auction.currentBidIdr) : null,
              heldAmountIdr: p.auction.heldAmountIdr ? Number(p.auction.heldAmountIdr) : 0,
              winningBidIdr: p.auction.winningBidIdr ? Number(p.auction.winningBidIdr) : null,
              bidCount: p.auction._count?.bids ?? 0,
              minimumNextBid:
                p.auction.currentBidIdr && p.auction.bidIncrementIdr
                  ? Number(p.auction.currentBidIdr) + Number(p.auction.bidIncrementIdr)
                  : p.auction.startingPriceIdr
                    ? Number(p.auction.startingPriceIdr)
                    : null,
            }
          : null,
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
            fullName: true,
            avatarUrl: true,
            isKycVerified: true,
            isVacationMode: true,
            vacationMessage: true,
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
        imageUrls: (chosen.imageUrls && chosen.imageUrls.length > 0) ? chosen.imageUrls : [chosen.imageUrl],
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

// 9b. GET /api/products/my-listings (FR-63: Seller My Listings)
router.get('/my-listings', requireAuth, async (req, res) => {
  try {
    const { status } = req.query;

    const where = {
      sellerId: req.user.id,
    };

    if (status && ['AVAILABLE', 'IN_ESCROW', 'SOLD'].includes(status.toUpperCase())) {
      where.status = status.toUpperCase();
    }

    where.AND = [
      {
        OR: [
          { auction: { is: null } },
          {
            auction: {
              is: {
                status: { notIn: BLOCKING_AUCTION_STATUSES },
              },
            },
          },
        ],
      },
    ];

    const products = await prisma.product.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      include: {
        auction: {
          select: {
            id: true,
            status: true,
            proposedStartPrice: true,
            rejectionCode: true,
            reviewNote: true,
            resubmitCount: true,
            startsAtUtc: true,
            endsAtUtc: true,
          },
        },
        seller: {
          select: {
            id: true,
            username: true,
            fullName: true,
            avatarUrl: true,
            isKycVerified: true,
          },
        },
      },
    });

    const formatted = products.map((p) => ({
      id: p.id,
      title: p.title,
      description: p.description,
      category: p.category,
      size: p.size,
      conditionRating: p.conditionRating,
      priceIdr: Number(p.priceIdr),
      imageUrl: p.imageUrl,
      imageUrls: (p.imageUrls && p.imageUrls.length > 0) ? p.imageUrls : [p.imageUrl],
      styleTags: p.styleTags,
      isTimedDrop: p.isTimedDrop,
      dropTimeUtc: p.dropTimeUtc,
      status: p.status,
      createdAt: p.createdAt,
      seller: p.seller,
      auction: p.auction
        ? {
            id: p.auction.id,
            status: p.auction.status,
            proposedStartPrice: Number(p.auction.proposedStartPrice),
            rejectionCode: p.auction.rejectionCode,
            reviewNote: p.auction.reviewNote,
            resubmitCount: p.auction.resubmitCount,
            startsAtUtc: p.auction.startsAtUtc,
            endsAtUtc: p.auction.endsAtUtc,
          }
        : null,
    }));

    return sendSuccess(res, {
      products: formatted,
      total: formatted.length,
    });
  } catch (error) {
    console.error('GET /products/my-listings error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat barang jualan saya.');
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
            isKycVerified: true,
            latitude: true,
            longitude: true,
            isVacationMode: true,
            vacationMessage: true,
          },
        },
        reviews: {
          orderBy: { createdAt: 'desc' },
          include: {
            reviewer: {
              select: { id: true, username: true, fullName: true, avatarUrl: true },
            },
          },
        },
        blockchain: {
          orderBy: { blockIndex: 'asc' },
        },
        auction: {
          include: {
            _count: { select: { bids: true } },
          },
        },
      },
    });

    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan.');
    }

    // Get seller aggregate rating
    const sellerReviewAgg = await prisma.review.aggregate({
      where: { sellerId: product.sellerId },
      _avg: { rating: true },
      _count: { rating: true },
    });

    const sellerRating = sellerReviewAgg._avg.rating
      ? Number(sellerReviewAgg._avg.rating.toFixed(1))
      : 5.0;
    const totalSellerReviews = sellerReviewAgg._count.rating || 0;

    return sendSuccess(res, {
      product: {
        ...product,
        priceIdr: Number(product.priceIdr),
        auction: product.auction
          ? {
              id: product.auction.id,
              status: product.auction.status,
              startingPriceIdr: product.auction.startingPriceIdr ? Number(product.auction.startingPriceIdr) : null,
              bidIncrementIdr: product.auction.bidIncrementIdr ? Number(product.auction.bidIncrementIdr) : null,
              startsAtUtc: product.auction.startsAtUtc,
              endsAtUtc: product.auction.endsAtUtc,
              currentBidIdr: product.auction.currentBidIdr ? Number(product.auction.currentBidIdr) : null,
              heldAmountIdr: product.auction.heldAmountIdr ? Number(product.auction.heldAmountIdr) : 0,
              winningBidIdr: product.auction.winningBidIdr ? Number(product.auction.winningBidIdr) : null,
              paymentDeadlineUtc: product.auction.paymentDeadlineUtc,
              paymentDefaultedAt: product.auction.paymentDefaultedAt,
              antiSnipingExtensions: product.auction.antiSnipingExtensions ?? 0,
              bidCount: product.auction._count?.bids ?? 0,
              minimumNextBid:
                product.auction.currentBidIdr && product.auction.bidIncrementIdr
                  ? Number(product.auction.currentBidIdr) + Number(product.auction.bidIncrementIdr)
                  : product.auction.startingPriceIdr
                    ? Number(product.auction.startingPriceIdr)
                    : null,
            }
          : null,
        imageUrls: (product.imageUrls && product.imageUrls.length > 0) ? product.imageUrls : [product.imageUrl],
        seller: {
          ...product.seller,
          sellerRating,
          totalReviews: totalSellerReviews,
        },
        reviews: product.reviews.map((r) => ({
          ...r,
          reviewer: r.reviewer,
        })),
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
router.post('/', requireAuth, uploadListingImages, async (req, res) => {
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
      saleMode,
      proposedStartPrice,
      sellerNote,
      latitude,
      longitude,
    } = req.body;

    if (!title || !description || !category || !size || !conditionRating || !priceIdr) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Semua field produk wajib diisi.');
    }

    if (!isValidSizeForCategory(category, size)) {
      return sendError(
        res,
        400,
        'VALIDATION_ERROR',
        `Ukuran "${size}" tidak valid untuk kategori ${category}.`,
      );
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

    let uploadedFiles = [];
    if (req.files) {
      if (Array.isArray(req.files.images)) {
        uploadedFiles.push(...req.files.images);
      }
      if (Array.isArray(req.files.image)) {
        uploadedFiles.push(...req.files.image);
      }
    } else if (req.file) {
      uploadedFiles.push(req.file);
    }

    let imageUrls = [];
    if (uploadedFiles.length > 0) {
      imageUrls = uploadedFiles.map((f) => f.secure_url || f.path);
    } else if (req.body.imageUrls) {
      try {
        imageUrls = typeof req.body.imageUrls === 'string'
          ? JSON.parse(req.body.imageUrls)
          : req.body.imageUrls;
      } catch (e) {
        imageUrls = [req.body.imageUrls];
      }
    } else if (req.body.imageUrl) {
      imageUrls = [req.body.imageUrl];
    } else {
      imageUrls = ['https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800'];
    }

    const imageUrl = imageUrls[0];

    const numericPrice = parseFloat(priceIdr);
    if (isNaN(numericPrice) || numericPrice <= 0) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Harga produk tidak valid.');
    }

    if (saleMode != null && !['DIRECT', 'AUCTION'].includes(saleMode)) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Metode penjualan tidak valid.');
    }
    if (sellerNote != null && (typeof sellerNote !== 'string' || sellerNote.length > 255)) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Catatan lelang maksimal 255 karakter.');
    }

    const isDrop = isTimedDrop === 'true' || isTimedDrop === true;
    const dropTime = isDrop && dropTimeUtc ? new Date(dropTimeUtc) : null;
    const isAuctionRequest = saleMode === 'AUCTION';
    const proposedAuctionPrice = Number(proposedStartPrice);
    if (isAuctionRequest && (!Number.isFinite(proposedAuctionPrice) || proposedAuctionPrice <= 0)) {
      return sendError(res, 400, 'VALIDATION_ERROR', 'Harga awal usulan lelang harus lebih dari 0.');
    }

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
          imageUrls,
          styleTags: parsedTags,
          isTimedDrop: !isAuctionRequest && isDrop,
          dropTimeUtc: isAuctionRequest ? null : dropTime,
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

      const auction = isAuctionRequest
        ? await tx.auction.create({
            data: {
              productId: createdProduct.id,
              requestedById: req.user.id,
              proposedStartPrice: proposedAuctionPrice,
              sellerNote: sellerNote?.trim() || null,
              status: 'PENDING',
            },
          })
        : null;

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
        auction,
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

// 12b. PUT /api/products/:id (FR-56: Update product details / Price Drop)
router.put('/:id', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;
    const { priceIdr, title, description, conditionRating } = req.body;

    const product = await prisma.product.findUnique({
      where: { id },
    });

    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan.');
    }

    if (product.sellerId !== req.user.id) {
      return sendError(res, 403, 'FORBIDDEN', 'Hanya penjual produk yang berhak memperbarui informasi produk.');
    }

    const blockingAuction = await findBlockingAuction(id);
    if (blockingAuction) {
      return sendError(
        res,
        409,
        'AUCTION_LOCKED',
        'Produk sedang terikat sesi lelang dan tidak dapat diubah sampai lelang selesai.'
      );
    }

    const oldPrice = Number(product.priceIdr);
    const updateData = {};
    let priceDropped = false;
    let newPrice = oldPrice;

    if (priceIdr !== undefined && priceIdr !== null) {
      const parsed = parseFloat(priceIdr);
      if (isNaN(parsed) || parsed <= 0) {
        return sendError(res, 400, 'VALIDATION_ERROR', 'Harga produk tidak valid.');
      }
      updateData.priceIdr = parsed;
      newPrice = parsed;
      if (newPrice < oldPrice) {
        priceDropped = true;
      }
    }

    if (title && title.trim()) updateData.title = title.trim();
    if (description && description.trim()) updateData.description = description.trim();
    if (conditionRating) updateData.conditionRating = conditionRating;

    const updated = await prisma.product.update({
      where: { id },
      data: updateData,
    });

    return sendSuccess(res, {
      product: {
        ...updated,
        priceIdr: Number(updated.priceIdr),
      },
      priceDropped,
      oldPrice,
      newPrice,
      dropAmount: priceDropped ? oldPrice - newPrice : 0,
    });
  } catch (error) {
    console.error('PUT /products/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memperbarui produk.');
  }
});

// 12c. DELETE /api/products/:id (FR-63: Delete Product Listing)
router.delete('/:id', requireAuth, async (req, res) => {
  try {
    const { id } = req.params;

    const product = await prisma.product.findUnique({
      where: { id },
    });

    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan.');
    }

    if (product.sellerId !== req.user.id) {
      return sendError(res, 403, 'FORBIDDEN', 'Hanya penjual produk yang berhak menghapus produk ini.');
    }

    if (product.status !== 'AVAILABLE') {
      return sendError(
        res,
        400,
        'CANNOT_DELETE_ACTIVE_OR_SOLD_PRODUCT',
        'Tidak dapat menghapus produk yang sedang dalam transaksi atau telah terjual.'
      );
    }

    const blockingAuction = await findBlockingAuction(id);
    if (blockingAuction) {
      return sendError(
        res,
        409,
        'AUCTION_LOCKED',
        'Produk sedang terikat sesi lelang dan tidak dapat dihapus sampai lelang selesai.'
      );
    }

    await prisma.product.delete({
      where: { id },
    });

    console.log(`[DELETE_PRODUCT] Product ${id} ("${product.title}") deleted by seller ${req.user.id}`);

    return sendSuccess(res, {
      message: 'Produk berhasil dihapus dari etalase.',
      id,
    });
  } catch (error) {
    console.error('DELETE /products/:id error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal menghapus produk dari etalase.');
  }
});

// 13. POST /api/products/:id/request-auction — ajukan barang existing ke lelang
router.post('/:id/request-auction', requireAuth, validateBody(requestAuctionSchema), async (req, res) => {
  try {
    const { id } = req.params;
    const { proposedStartPrice, note } = req.body;

    const product = await prisma.product.findUnique({
      where: { id },
      include: { auction: { select: { id: true, status: true } } },
    });

    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan.');
    }
    if (product.sellerId !== req.user.id) {
      return sendError(res, 403, 'FORBIDDEN', 'Hanya pemilik produk yang bisa mengajukan lelang.');
    }
    if (product.status !== 'AVAILABLE') {
      return sendError(res, 409, 'PRODUCT_UNAVAILABLE', 'Produk harus berstatus AVAILABLE untuk diajukan ke lelang.');
    }
    if (product.auction) {
      const blockingStatuses = ['PENDING', 'SCHEDULED', 'ACTIVE', 'PENDING_PAYMENT'];
      if (blockingStatuses.includes(product.auction.status)) {
        return sendError(res, 409, 'AUCTION_EXISTS', 'Produk ini sudah memiliki lelang aktif.');
      }
    }

    const auction = product.auction
      ? await resubmitAuction({
          auctionId: product.auction.id,
          sellerId: req.user.id,
          proposedStartPrice,
          note,
        })
      : await prisma.auction.create({
          data: {
            productId: id,
            requestedById: req.user.id,
            proposedStartPrice,
            sellerNote: note?.trim() || null,
            status: 'PENDING',
          },
        });

    return sendSuccess(res, { auction }, 201);
  } catch (error) {
    if (error.statusCode && error.code) {
      return sendError(res, error.statusCode, error.code, error.message);
    }
    console.error('POST /products/:id/request-auction error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal mengajukan lelang.');
  }
});

// 14. POST /api/products/sync-cart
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
