/**
 * Visual search evaluation.
 *
 * Protocol: N products are held out as queries. Each query image is a
 * Cloudinary-transformed version of the product photo (re-cropped to a square,
 * downscaled, slightly rotated and darkened), which simulates a buyer pointing a
 * phone at the item instead of reusing the catalog rendering. The correct answer
 * is the product the query was derived from.
 *
 * Two retrievers are compared on the exact same index and the exact same
 * queries:
 *   - image query  (what the feature does)
 *   - text query   (title + description, as a control)
 *
 * Metrics: Top-1, Top-3, MRR.
 *
 * Run: node scripts/evaluation/eval-visual-search.js [--queries=30]
 */

// Loads .env before the Gemini client is constructed.
require('../../src/config/env');

const prisma = require('../../src/config/prisma');
const { embedImageBuffer, embedText } = require('../../src/config/gemini');
const { loadIndex, normalizeVector } = require('../../src/services/visualSearch.service');

const DEFAULT_QUERY_COUNT = 30;
const DELAY_MS = 80;

// Two photographic conditions: a mild one (re-crop/resize, as a buyer re-shoots
// the same item) and a harsh one (aggressive zoom, rotation, grayscale, blur).
// Reporting both shows where the retriever actually breaks.
const CONDITIONS = [
  {
    label: 'Image (mild)',
    kind: 'image',
    transform: 'w_320,h_320,c_fill,g_center,a_8,e_brightness:-8,q_auto',
  },
  {
    label: 'Image (harsh)',
    kind: 'image',
    transform: 'w_220,h_220,c_fill,g_center,a_22,e_grayscale,e_blur:200,q_auto',
  },
  { label: 'Text (control)', kind: 'text' },
];

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

function parseQueryCount() {
  const flag = process.argv.find((argument) => argument.startsWith('--queries='));
  if (!flag) return DEFAULT_QUERY_COUNT;
  const value = Number(flag.split('=')[1]);
  return Number.isFinite(value) && value > 0 ? Math.floor(value) : DEFAULT_QUERY_COUNT;
}

function buildQueryUrl(imageUrl, transform) {
  if (!imageUrl.includes('/upload/')) return imageUrl;
  return imageUrl.replace('/upload/', `/upload/${transform}/`);
}

async function fetchImage(url) {
  const response = await fetch(url);
  if (!response.ok) {
    throw new Error(`IMAGE_FETCH_FAILED ${response.status} for ${url}`);
  }
  return {
    buffer: Buffer.from(await response.arrayBuffer()),
    mimeType: (response.headers.get('content-type') || 'image/jpeg').split(';')[0],
  };
}

function rankOf(targetId, matches) {
  const index = matches.findIndex((match) => match.id === targetId);
  return index === -1 ? null : index + 1;
}

function summarize(results, label) {
  const total = results.length;
  const top1 = results.filter((result) => result.rank === 1).length;
  const top3 = results.filter((result) => result.rank !== null && result.rank <= 3).length;
  const mrr = results.reduce(
    (sum, result) => sum + (result.rank === null ? 0 : 1 / result.rank),
    0
  ) / total;
  const averageSimilarity = results.reduce((sum, result) => sum + result.similarity, 0) / total;

  return {
    label,
    total,
    top1: (top1 / total) * 100,
    top3: (top3 / total) * 100,
    mrr,
    averageSimilarity,
  };
}

function score(index, queryVector, limit = 10) {
  return index.items
    .map((item) => {
      let dot = 0;
      for (let offset = 0; offset < item.vector.length; offset += 1) {
        dot += item.vector[offset] * queryVector[offset];
      }
      return { id: item.id, score: dot };
    })
    .sort((a, b) => b.score - a.score)
    .slice(0, limit);
}

async function run() {
  const queryCount = parseQueryCount();
  const index = await loadIndex();

  const products = await prisma.product.findMany({
    where: { status: 'AVAILABLE' },
    select: { id: true, title: true, description: true, imageUrl: true },
    orderBy: { id: 'asc' },
  });

  const indexed = new Set(index.items.map((item) => item.id));
  const candidates = products.filter(
    (product) => indexed.has(product.id) && product.imageUrl && product.imageUrl.includes('/upload/')
  );

  if (candidates.length === 0) {
    console.error('No indexed products available for evaluation.');
    process.exitCode = 1;
    return;
  }

  // Even spacing across the catalog avoids sampling only one category.
  const step = Math.max(1, Math.floor(candidates.length / queryCount));
  const queries = candidates.filter((_, position) => position % step === 0).slice(0, queryCount);

  console.log(`Index: ${index.items.length} items (${index.dimensions}d, ${index.model})`);
  console.log(`Queries: ${queries.length} held-out product images\n`);

  for (const condition of CONDITIONS.filter((entry) => entry.kind === 'image')) {
    const preflight = await fetch(buildQueryUrl(queries[0].imageUrl, condition.transform));
    if (!preflight.ok) {
      console.error(
        `Transform preflight failed for "${condition.label}" (${preflight.status}). Cloudinary transformations may be disabled.`
      );
      process.exitCode = 1;
      return;
    }
  }

  const resultsByCondition = new Map(CONDITIONS.map((condition) => [condition.label, []]));
  const failures = [];

  for (const product of queries) {
    for (const condition of CONDITIONS) {
      try {
        let vector;
        if (condition.kind === 'text') {
          vector = await embedText(`${product.title}. ${product.description}`.slice(0, 2000));
        } else {
          const query = await fetchImage(buildQueryUrl(product.imageUrl, condition.transform));
          vector = await embedImageBuffer({
            data: query.buffer.toString('base64'),
            mimeType: query.mimeType,
          });
        }

        const normalized = normalizeVector(Float32Array.from(vector));
        const matches = score(index, normalized);
        resultsByCondition.get(condition.label).push({
          id: product.id,
          rank: rankOf(product.id, matches),
          similarity: matches[0]?.score ?? 0,
        });
        process.stdout.write('.');
        await sleep(DELAY_MS);
      } catch (error) {
        failures.push({ id: product.id, title: product.title, condition: condition.label, error: error.message });
        process.stdout.write('x');
      }
    }
  }
  console.log('');

  const summary = CONDITIONS.map((condition) => {
    const results = resultsByCondition.get(condition.label);
    return results.length > 0 ? summarize(results, condition.label) : null;
  }).filter(Boolean);

  if (summary.length === 0) {
    console.error('\nNo successful queries; nothing to report.');
    process.exitCode = 1;
    return;
  }

  const widths = [20, 5, 8, 8, 7, 10];
  const line = (cells) => cells.map((cell, i) => String(cell).padEnd(widths[i])).join('  ');
  console.log(line(['Retriever', 'N', 'Top-1', 'Top-3', 'MRR', 'Avg sim']));
  console.log(widths.map((width) => '-'.repeat(width)).join('  '));
  for (const row of summary) {
    console.log(
      line([
        row.label,
        row.total,
        `${row.top1.toFixed(1)}%`,
        `${row.top3.toFixed(1)}%`,
        row.mrr.toFixed(3),
        row.averageSimilarity.toFixed(3),
      ])
    );
  }

  const primaryMisses = resultsByCondition.get(CONDITIONS[0].label).filter((result) => result.rank !== 1);
  if (primaryMisses.length > 0) {
    console.log(`\n${CONDITIONS[0].label} misses (${primaryMisses.length}/${resultsByCondition.get(CONDITIONS[0].label).length}):`);
    for (const miss of primaryMisses.slice(0, 8)) {
      const product = queries.find((entry) => entry.id === miss.id);
      console.log(`  rank ${miss.rank ?? '>10'} | ${product?.title?.slice(0, 60)}`);
    }
  }

  if (failures.length > 0) {
    console.warn(`\n${failures.length} query(ies) failed:`);
    for (const failure of failures.slice(0, 5)) {
      console.warn(`  ${failure.title} -> ${failure.error}`);
    }
  }

  console.log('\nDone.');
}

run()
  .catch((error) => {
    console.error('Evaluation failed:', error);
    process.exitCode = 1;
  })
  .finally(() => prisma.$disconnect());
