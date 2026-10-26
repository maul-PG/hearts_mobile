/**
 * Visual search ("cari dengan foto").
 *
 * Product images are embedded once by scripts/index-product-embeddings.js and
 * stored as base64 float32 blobs. A query photo is embedded at request time and
 * compared with brute-force cosine similarity: with a catalog in the hundreds
 * this is faster and simpler than adding a vector database.
 */

const fs = require('fs/promises');
const path = require('path');

const prisma = require('../config/prisma');
const { embedImageBuffer } = require('../config/gemini');

const INDEX_PATH = path.join(__dirname, '..', '..', 'data', 'product-embeddings.json');
const MAX_LIMIT = 20;
const DEFAULT_LIMIT = 8;

let cachedIndex = null;
let pendingLoad = null;

function decodeVector(encoded) {
  const buffer = Buffer.from(encoded, 'base64');
  const bytes = buffer.buffer.slice(buffer.byteOffset, buffer.byteOffset + buffer.byteLength);
  return normalizeVector(new Float32Array(bytes));
}

function normalizeVector(vector) {
  let norm = 0;
  for (let index = 0; index < vector.length; index += 1) {
    norm += vector[index] * vector[index];
  }
  norm = Math.sqrt(norm);
  if (norm > 0) {
    for (let index = 0; index < vector.length; index += 1) {
      vector[index] /= norm;
    }
  }
  return vector;
}

function encodeVector(vector) {
  const normalized = normalizeVector(Float32Array.from(vector));
  return Buffer.from(normalized.buffer, normalized.byteOffset, normalized.byteLength).toString('base64');
}

async function loadIndex() {
  if (cachedIndex) return cachedIndex;
  if (pendingLoad) return pendingLoad;

  pendingLoad = (async () => {
    const raw = await fs.readFile(INDEX_PATH, 'utf8');
    const parsed = JSON.parse(raw);
    const items = (parsed.items || [])
      .filter((item) => item && item.id && item.vector)
      .map((item) => ({ id: item.id, imageUrl: item.imageUrl, vector: decodeVector(item.vector) }));

    cachedIndex = {
      model: parsed.model,
      dimensions: parsed.dimensions,
      generatedAt: parsed.generatedAt,
      items,
    };
    return cachedIndex;
  })();

  try {
    return await pendingLoad;
  } finally {
    pendingLoad = null;
  }
}

function scoreAgainstIndex(index, queryVector, limit) {
  const matches = [];
  for (const item of index.items) {
    if (item.vector.length !== queryVector.length) continue;
    let score = 0;
    for (let offset = 0; offset < item.vector.length; offset += 1) {
      score += item.vector[offset] * queryVector[offset];
    }
    matches.push({ id: item.id, score });
  }

  return matches.sort((a, b) => b.score - a.score).slice(0, limit);
}

function clampLimit(limit) {
  const parsed = Number(limit);
  if (!Number.isFinite(parsed)) return DEFAULT_LIMIT;
  return Math.min(MAX_LIMIT, Math.max(1, Math.floor(parsed)));
}

async function searchProductsByImage({ buffer, mimeType, limit }) {
  const index = await loadIndex();
  if (index.items.length === 0) {
    return { matches: [], indexSize: 0, model: index.model };
  }

  const rawVector = await embedImageBuffer({ data: buffer.toString('base64'), mimeType });
  const queryVector = normalizeVector(Float32Array.from(rawVector));
  if (queryVector.length !== index.dimensions) {
    throw new Error(`EMBEDDING_DIMENSION_MISMATCH: query ${queryVector.length} vs index ${index.dimensions}`);
  }

  const ranked = scoreAgainstIndex(index, queryVector, clampLimit(limit));
  if (ranked.length === 0) {
    return { matches: [], indexSize: index.items.length, model: index.model };
  }

  const products = await prisma.product.findMany({
    where: { id: { in: ranked.map((entry) => entry.id) }, status: 'AVAILABLE' },
    select: {
      id: true,
      title: true,
      category: true,
      size: true,
      conditionRating: true,
      priceIdr: true,
      imageUrl: true,
    },
  });

  const byId = new Map(products.map((product) => [product.id, product]));
  const matches = ranked
    .filter((entry) => byId.has(entry.id))
    .map((entry) => {
      const product = byId.get(entry.id);
      return {
        id: product.id,
        title: product.title,
        category: product.category,
        size: product.size,
        conditionRating: product.conditionRating,
        priceIdr: Number(product.priceIdr),
        imageUrl: product.imageUrl,
        similarity: Number(entry.score.toFixed(4)),
      };
    });

  return { matches, indexSize: index.items.length, model: index.model };
}

function compareIndexToCatalog(indexItems, products) {
  const indexedById = new Map(indexItems.map((item) => [item.id, item]));
  const availableIds = new Set(products.map((product) => product.id));
  let missing = 0;
  let stale = 0;

  for (const product of products) {
    const indexed = indexedById.get(product.id);
    if (!indexed) {
      missing += 1;
    } else if (indexed.imageUrl !== product.imageUrl) {
      stale += 1;
    }
  }

  const orphaned = indexItems.filter((item) => !availableIds.has(item.id)).length;

  return {
    missing,
    stale,
    orphaned,
    isFresh: missing === 0 && stale === 0,
  };
}

async function checkVisualIndexFreshness() {
  const index = await loadIndex();
  const products = await prisma.product.findMany({
    where: { status: 'AVAILABLE' },
    select: { id: true, imageUrl: true },
  });
  const comparison = compareIndexToCatalog(index.items, products);

  return {
    ready: true,
    indexItems: index.items.length,
    availableProducts: products.length,
    ...comparison,
    generatedAt: index.generatedAt,
  };
}

async function getIndexStatus() {
  try {
    const index = await loadIndex();
    return {
      ready: true,
      model: index.model,
      dimensions: index.dimensions,
      items: index.items.length,
      generatedAt: index.generatedAt,
    };
  } catch (error) {
    return { ready: false, reason: error.code === 'ENOENT' ? 'index_missing' : 'index_unreadable' };
  }
}

module.exports = {
  INDEX_PATH,
  checkVisualIndexFreshness,
  compareIndexToCatalog,
  decodeVector,
  encodeVector,
  getIndexStatus,
  loadIndex,
  normalizeVector,
  searchProductsByImage,
};
