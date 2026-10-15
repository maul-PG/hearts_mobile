const express = require('express');
const prisma = require('../config/prisma');
const { sendSuccess, sendError } = require('../utils/response.util');
const { verifyProductChain } = require('../utils/blockchain.util');

const router = express.Router();

// 18. GET /api/blockchain/:productId/verify
router.get('/:productId/verify', async (req, res) => {
  try {
    const { productId } = req.params;

    const product = await prisma.product.findUnique({
      where: { id: productId },
    });

    if (!product) {
      return sendError(res, 404, 'PRODUCT_NOT_FOUND', 'Produk tidak ditemukan di sistem.');
    }

    const blocks = await prisma.blockchainLedger.findMany({
      where: { productId },
      orderBy: { blockIndex: 'asc' },
    });

    const verificationResult = verifyProductChain(blocks);

    return sendSuccess(res, {
      productId,
      isValid: verificationResult.isValid,
      status: verificationResult.status,
      totalBlocks: verificationResult.totalBlocks,
      chain: verificationResult.chain,
    });
  } catch (error) {
    console.error('GET /blockchain/:productId/verify error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memverifikasi rantai integritas blockchain.');
  }
});

module.exports = router;
