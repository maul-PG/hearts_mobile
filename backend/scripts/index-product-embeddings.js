/**
 * Builds the visual search index.
 *
 * Every product image is sent to gemini-embedding-2 and the resulting vector is
 * stored as base64 float32 next to the image URL. Rebuilding is incremental:
 * unchanged images keep their old vector unless --force is passed.
 *
 * Run: node scripts/index-product-embeddings.js [--force]
 */

const fs = require('fs/promises');
const path = require('path');

// Loads .env before the Gemini client is constructed.
require('../src/config/env');

const prisma = require('../src/config/prisma');
const { embedImageBuffer } = require('../src/config/gemini');
const { INDEX_PATH, encodeVector } = require('../src/services/visualSearch.service');

const MODEL = process.env.GEMINI_EMBEDDING_MODEL || 'gemini-embedding-2';
const DELAY_MS = 120;

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

async function loadExisting() {
  try {
    const raw = await fs.readFile(INDEX_PATH, 'utf8');
    const parsed = JSON.parse(raw);
    return new Map((parsed.items || []).map((item) => [item.id, item]));
  } catch (error) {
    if (error.code === 'ENOENT') return new Map();
    throw error;
  }
}

async function embedImageUrl(imageUrl) {
  const response = await fetch(imageUrl);
  if (!response.ok) {
    throw new Error(`IMAGE_FETCH_FAILED ${response.status}`);
  }
  const buffer = Buffer.from(await response.arrayBuffer());
  const mimeType = (response.headers.get('content-type') || 'image/jpeg').split(';')[0];
  return embedImageBuffer({ data: buffer.toString('base64'), mimeType });
}

async function embedWithRetry(imageUrl, attempts = 2) {
  let lastError;
  for (let attempt = 1; attempt <= attempts; attempt += 1) {
    try {
      return await embedImageUrl(imageUrl);
    } catch (error) {
      lastError = error;
      if (attempt < attempts) await sleep(400 * attempt);
    }
  }
  throw lastError;
}

async function run() {
  const force = process.argv.includes('--force');

  const products = await prisma.product.findMany({
    where: { status: 'AVAILABLE' },
    select: { id: true, title: true, imageUrl: true },
    orderBy: { id: 'asc' },
  });

  if (products.length === 0) {
    console.error('No AVAILABLE products to index.');
    process.exitCode = 1;
    return;
  }

  const existing = force ? new Map() : await loadExisting();
  const items = [];
  let reused = 0;
  let embedded = 0;
  let dimensions = null;
  const failures = [];

  for (const product of products) {
    const previous = existing.get(product.id);
    if (previous && previous.imageUrl === product.imageUrl && previous.vector) {
      items.push({ id: product.id, imageUrl: product.imageUrl, vector: previous.vector });
      dimensions = dimensions || Buffer.from(previous.vector, 'base64').byteLength / 4;
      reused += 1;
      continue;
    }

    try {
      const vector = await embedWithRetry(product.imageUrl);
      items.push({ id: product.id, imageUrl: product.imageUrl, vector: encodeVector(vector) });
      dimensions = dimensions || vector.length;
      embedded += 1;
      process.stdout.write('.');
      await sleep(DELAY_MS);
    } catch (error) {
      failures.push({ id: product.id, title: product.title, error: error.message });
      process.stdout.write('x');
    }
  }

  if (embedded > 0) console.log('');

  if (items.length === 0) {
    console.error('No embeddings produced; index file left untouched.');
    process.exitCode = 1;
    return;
  }

  const payload = {
    model: MODEL,
    dimensions,
    generatedAt: new Date().toISOString(),
    items,
  };

  await fs.mkdir(path.dirname(INDEX_PATH), { recursive: true });
  await fs.writeFile(INDEX_PATH, JSON.stringify(payload));

  console.log(`Indexed: ${items.length}/${products.length} (embedded ${embedded}, reused ${reused})`);
  console.log(`Written: ${INDEX_PATH}`);
  console.log(`Size: ${(Buffer.byteLength(JSON.stringify(payload)) / 1024 / 1024).toFixed(2)} MB`);

  if (failures.length > 0) {
    console.warn(`\n${failures.length} image(s) failed:`);
    for (const failure of failures.slice(0, 10)) {
      console.warn(`  ${failure.id} ${failure.title} -> ${failure.error}`);
    }
  }

  if (items.length === 0) {
    process.exitCode = 1;
  }
}

run()
  .catch((error) => {
    console.error('Index build failed:', error);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
