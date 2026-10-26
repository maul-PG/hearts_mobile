const assert = require('node:assert/strict');
const fs = require('node:fs');

const { normalizeVisualAnalysis } = require('../src/config/gemini');
const { buildPriceEstimate, deriveStyleTags } = require('../src/services/pricing.service');
const {
  INDEX_PATH,
  compareIndexToCatalog,
  decodeVector,
  encodeVector,
  normalizeVector,
} = require('../src/services/visualSearch.service');
const { resolveImageMime } = require('../src/utils/imageMime.util');

function check(name, fn) {
  fn();
  console.log(`[PASS] ${name}`);
}

check('keeps a real image MIME type', () => {
  assert.equal(
    resolveImageMime({ mimetype: 'image/png', originalname: 'photo.bin' }),
    'image/png'
  );
});

check('infers the image MIME from an octet-stream filename', () => {
  assert.equal(
    resolveImageMime({ mimetype: 'application/octet-stream', originalname: 'QUERY.JPG' }),
    'image/jpeg'
  );
  assert.equal(
    resolveImageMime({ mimetype: 'application/octet-stream', originalname: 'look.webp' }),
    'image/webp'
  );
  assert.equal(
    resolveImageMime({ mimetype: 'application/octet-stream', originalname: 'unknown.bin' }),
    'image/jpeg'
  );
});

check('normalizes a visual analysis payload', () => {
  const analysis = normalizeVisualAnalysis({
    isFashion: true,
    outfitSummary: '  Jaket hijau dengan siluet terstruktur.  ',
    items: [
      {
        itemType: '  Jaket Quilted ',
        category: 'Outerwear',
        colors: ['Hijau', 'hijau', ' '],
        styleTags: ['Casual', ' casual '],
      },
      {
        itemType: '',
        category: '',
        colors: [],
        styleTags: [],
      },
    ],
    searchKeywords: ['  jaket quilted  ', 'JAKET QUILTED', ''],
  });

  assert.equal(analysis.outfitSummary, 'Jaket hijau dengan siluet terstruktur.');
  assert.equal(analysis.items.length, 1);
  assert.deepEqual(analysis.items[0].colors, ['Hijau']);
  assert.deepEqual(analysis.items[0].styleTags, ['Casual']);
  assert.deepEqual(analysis.searchKeywords, ['jaket quilted']);
});

check('derives fallback keywords from detected items', () => {
  const analysis = normalizeVisualAnalysis({
    isFashion: true,
    outfitSummary: 'Look hijau.',
    items: [
      {
        itemType: 'Jaket',
        category: 'Outerwear',
        colors: ['Hijau'],
        styleTags: [],
      },
    ],
    searchKeywords: [],
  });

  assert.deepEqual(analysis.searchKeywords, ['Hijau Jaket']);
});

check('rejects non-object visual analysis payloads', () => {
  assert.equal(normalizeVisualAnalysis(null), null);
  assert.equal(normalizeVisualAnalysis([]), null);
});

check('round-trips normalized float32 vectors', () => {
  const normalized = normalizeVector(Float32Array.from([3, 4]));
  assert.ok(Math.abs(normalized[0] - 0.6) < 1e-6);
  assert.ok(Math.abs(normalized[1] - 0.8) < 1e-6);

  const decoded = decodeVector(encodeVector([3, 4]));
  assert.ok(Math.abs(decoded[0] - 0.6) < 1e-6);
  assert.ok(Math.abs(decoded[1] - 0.8) < 1e-6);
});

check('keeps the committed visual index internally consistent', () => {
  const index = JSON.parse(fs.readFileSync(INDEX_PATH, 'utf8'));
  assert.ok(Array.isArray(index.items) && index.items.length > 0);
  assert.ok(Number.isInteger(index.dimensions) && index.dimensions > 0);

  const ids = new Set();
  for (const item of index.items) {
    assert.ok(item.id && item.imageUrl && item.vector);
    assert.ok(!ids.has(item.id), `Duplicate index id: ${item.id}`);
    ids.add(item.id);
    assert.equal(decodeVector(item.vector).length, index.dimensions);
  }

  console.log(
    `       index=${index.items.length} items, dimensions=${index.dimensions}, generatedAt=${index.generatedAt}`
  );
});

check('detects missing, changed, and orphaned index entries', () => {
  const result = compareIndexToCatalog(
    [
      { id: 'p1', imageUrl: 'same.jpg' },
      { id: 'p2', imageUrl: 'old.jpg' },
      { id: 'p3', imageUrl: 'orphan.jpg' },
    ],
    [
      { id: 'p1', imageUrl: 'same.jpg' },
      { id: 'p2', imageUrl: 'new.jpg' },
      { id: 'p4', imageUrl: 'missing.jpg' },
    ]
  );

  assert.deepEqual(result, {
    missing: 1,
    stale: 1,
    orphaned: 1,
    isFresh: false,
  });
});

check('reports a fresh index when every product matches', () => {
  const result = compareIndexToCatalog(
    [{ id: 'p1', imageUrl: 'same.jpg' }],
    [{ id: 'p1', imageUrl: 'same.jpg' }]
  );

  assert.deepEqual(result, {
    missing: 0,
    stale: 0,
    orphaned: 0,
    isFresh: true,
  });
});

check('produces deterministic comparable-based pricing', () => {
  const catalog = [
    {
      id: 'p1',
      title: 'Burberry Quilted Jacket',
      category: 'Outerwear',
      size: 'M',
      conditionRating: 'Used - Very Good',
      priceIdr: 1200000,
      styleTags: ['Burberry', 'Quilted', 'Outerwear'],
    },
    {
      id: 'p2',
      title: 'Burberry Quilted Coat',
      category: 'Outerwear',
      size: 'M',
      conditionRating: 'Used - Very Good',
      priceIdr: 1500000,
      styleTags: ['Burberry', 'Quilted', 'Outerwear'],
    },
    {
      id: 'p3',
      title: 'Burberry Quilted Jacket',
      category: 'Outerwear',
      size: 'M',
      conditionRating: 'Used - Very Good',
      priceIdr: 1800000,
      styleTags: ['Burberry', 'Quilted', 'Outerwear'],
    },
    {
      id: 'p4',
      title: 'Burberry Quilted Jacket',
      category: 'Outerwear',
      size: 'L',
      conditionRating: 'Used - Very Good',
      priceIdr: 2000000,
      styleTags: ['Burberry', 'Quilted', 'Outerwear'],
    },
  ];

  const target = {
    id: null,
    title: 'Burberry Quilted Jacket',
    category: 'Outerwear',
    size: 'M',
    conditionRating: 'Used - Very Good',
    styleTags: deriveStyleTags({
      title: 'Burberry Quilted Jacket',
      brand: 'Burberry',
      category: 'Outerwear',
    }),
  };

  const estimate = buildPriceEstimate(target, catalog);
  assert.equal(estimate.method, 'COMPARABLES');
  assert.ok(estimate.suggestedPriceIdr > 0);
  assert.ok(estimate.lowIdr <= estimate.suggestedPriceIdr);
  assert.ok(estimate.suggestedPriceIdr <= estimate.highIdr);

  const repeated = buildPriceEstimate(target, catalog);
  assert.equal(repeated.suggestedPriceIdr, estimate.suggestedPriceIdr);

  const excluded = buildPriceEstimate({ ...target, id: 'p1' }, catalog);
  assert.ok(!excluded.comparables.some((entry) => entry.id === 'p1'));
});

console.log('aiContract.test.js passed');
