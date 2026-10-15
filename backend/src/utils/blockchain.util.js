const crypto = require('crypto');

const GENESIS_PREVIOUS_HASH = '0'.repeat(64);

/**
 * Deterministically calculates the SHA-256 hash of a product blockchain block.
 *
 * @param {Object} params
 * @param {number} params.blockIndex
 * @param {string} params.timestampIso - ISO 8601 string representation of UTC timestamp
 * @param {string} params.productId
 * @param {string} params.sellerId
 * @param {string|null} params.buyerId
 * @param {number|string|Object} params.priceIdr
 * @param {string} params.conditionSnapshot
 * @param {string} params.previousHash
 * @returns {string} 64-char hexadecimal SHA-256 hash
 */
function calculateBlockHash({
  blockIndex,
  timestampIso,
  productId,
  sellerId,
  buyerId,
  priceIdr,
  conditionSnapshot,
  previousHash,
}) {
  const payload = [
    blockIndex,
    timestampIso,
    productId,
    sellerId,
    buyerId || 'GENESIS',
    Number(priceIdr).toFixed(2),
    conditionSnapshot,
    previousHash,
  ].join('|');

  return crypto.createHash('sha256').update(payload).digest('hex');
}

/**
 * Helper to construct Genesis Block (#0) data ready for Prisma insertion
 *
 * @param {Object} params
 * @param {string} params.productId
 * @param {string} params.sellerId
 * @param {number|string} params.priceIdr
 * @param {string} params.conditionSnapshot
 * @returns {Object} Ready-to-insert BlockchainLedger object
 */
function createGenesisBlockData({ productId, sellerId, priceIdr, conditionSnapshot }) {
  const now = new Date();
  const timestampIso = now.toISOString();

  const currentHash = calculateBlockHash({
    blockIndex: 0,
    timestampIso,
    productId,
    sellerId,
    buyerId: null,
    priceIdr,
    conditionSnapshot,
    previousHash: GENESIS_PREVIOUS_HASH,
  });

  return {
    productId,
    blockIndex: 0,
    timestamp: now,
    sellerId,
    buyerId: null,
    priceIdr,
    conditionSnapshot,
    previousHash: GENESIS_PREVIOUS_HASH,
    currentHash,
  };
}

/**
 * Verifies the integrity of a product's blockchain ledger
 *
 * @param {Array<Object>} blocks Array of BlockchainLedger records for a single product
 * @returns {Object} Verification summary with chain breakdown
 */
function verifyProductChain(blocks) {
  if (!blocks || blocks.length === 0) {
    return {
      isValid: false,
      status: 'EMPTY_CHAIN',
      totalBlocks: 0,
      chain: [],
    };
  }

  // Sort ascending by blockIndex
  const sortedBlocks = [...blocks].sort((a, b) => a.blockIndex - b.blockIndex);

  let isChainValid = true;
  const verifiedChain = [];

  for (let i = 0; i < sortedBlocks.length; i++) {
    const block = sortedBlocks[i];
    const timestampIso =
      block.timestamp instanceof Date
        ? block.timestamp.toISOString()
        : new Date(block.timestamp).toISOString();

    const expectedPreviousHash =
      i === 0 ? GENESIS_PREVIOUS_HASH : sortedBlocks[i - 1].currentHash;

    const isPrevHashMatching = block.previousHash === expectedPreviousHash;

    const recomputedHash = calculateBlockHash({
      blockIndex: block.blockIndex,
      timestampIso,
      productId: block.productId,
      sellerId: block.sellerId,
      buyerId: block.buyerId,
      priceIdr: block.priceIdr,
      conditionSnapshot: block.conditionSnapshot,
      previousHash: block.previousHash,
    });

    const isHashMatching = recomputedHash === block.currentHash;
    const isBlockValid = isPrevHashMatching && isHashMatching;

    if (!isBlockValid) {
      isChainValid = false;
    }

    verifiedChain.push({
      blockIndex: block.blockIndex,
      timestamp: block.timestamp,
      sellerId: block.sellerId,
      buyerId: block.buyerId,
      priceIdr: Number(block.priceIdr).toFixed(2),
      previousHash: block.previousHash,
      currentHash: block.currentHash,
      recomputedHash,
      isPreviousHashValid: isPrevHashMatching,
      isHashValid: isHashMatching,
      isBlockValid,
    });
  }

  return {
    isValid: isChainValid,
    status: isChainValid ? 'VERIFIED' : 'TAMPERED',
    totalBlocks: verifiedChain.length,
    chain: verifiedChain,
  };
}

module.exports = {
  GENESIS_PREVIOUS_HASH,
  calculateBlockHash,
  createGenesisBlockData,
  verifyProductChain,
};
