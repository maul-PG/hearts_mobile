const app = require('../../src/index');
const prisma = require('../../src/config/prisma');
const {
  detectOutOfScope,
  extractStylistSignals,
  parseBudget,
  parseSize,
  resolveExcludedIds,
  selectFocusCandidates,
  validateRecommendations,
} = require('../../src/utils/stylistCatalog.util');

let server;
let baseUrl;
let passed = 0;
let failed = 0;

function assert(condition, message) {
  if (condition) {
    console.log(`  [PASS] ${message}`);
    passed++;
  } else {
    console.error(`  [FAIL] ${message}`);
    failed++;
    process.exitCode = 1;
  }
}

async function request(path, options = {}) {
  const response = await fetch(`${baseUrl}${path}`, {
    method: options.method || 'GET',
    headers: {
      'Content-Type': 'application/json',
      ...(options.headers || {}),
    },
    body: options.body ? JSON.stringify(options.body) : undefined,
  });
  const json = await response.json();
  return { status: response.status, body: json };
}

async function runTests() {
  await new Promise((resolve) => {
    server = app.listen(0, () => {
      baseUrl = `http://localhost:${server.address().port}`;
      resolve();
    });
  });

  try {
    console.log('--- Stylist Utility Checks ---');
    assert(parseBudget('budget 1,5 juta') === 1500000, 'parseBudget handles 1,5 juta');
    assert(parseBudget('maksimal 500rb') === 500000, 'parseBudget handles 500rb');
    assert(parseSize('ukuran M') === 'M', 'parseSize handles explicit M');
    assert(detectOutOfScope('Cara top up Hearts Pay gimana?') === true, 'detectOutOfScope catches Hearts Pay');
    assert(detectOutOfScope('Outfit kuliah santai') === false, 'detectOutOfScope allows styling');
    const invalid = validateRecommendations(['not-a-real-id'], [], 1000000);
    assert(invalid.hadInvalid === true && invalid.products.length === 0, 'validateRecommendations rejects unknown IDs');

    const fixtureProducts = [
      { id: 'top-1', title: 'White Formal Shirt', description: 'Rapi untuk kantor', category: 'Tops', size: 'M', conditionRating: 'Excellent', styleTags: ['formal'], priceIdr: 500000, createdAt: new Date('2026-01-01') },
      { id: 'pants-1', title: 'Tailored Office Trousers', description: 'Potongan rapi', category: 'Pants', size: 'M', conditionRating: 'Good', styleTags: ['formal'], priceIdr: 600000, createdAt: new Date('2026-01-02') },
      { id: 'scarf-1', title: 'Silk Scarf', description: 'Aksesori pelengkap', category: 'Accessories', size: 'One Size', conditionRating: 'Mint', styleTags: ['silk'], priceIdr: 300000, createdAt: new Date('2026-01-03') },
      { id: 'bag-1', title: 'Leather Tote', description: 'Tas kerja', category: 'Bags', size: 'One Size', conditionRating: 'Good', styleTags: ['classic'], priceIdr: 700000, createdAt: new Date('2026-01-04') },
    ];

    const formalSignals = extractStylistSignals(
      'Pakaian kerja formal budget di bawah 1 juta',
      [{ role: 'user', content: 'Outfit kuliah santai' }]
    );
    assert(formalSignals.occasion === 'smartCasual', 'Latest formal message overrides casual history occasion');
    assert(formalSignals.requiresApparel === true, 'Outfit request requires apparel');
    assert(formalSignals.categories.length === 0, 'Generic pakaian request does not invent a category');
    assert(
      extractStylistSignals('Outfit pesta formal malam').occasion === 'evening',
      'Explicit evening cues take precedence over formal'
    );

    const accessorySignals = extractStylistSignals('Aksesoris formal yang cocok?', []);
    assert(accessorySignals.requiresApparel === false, 'Explicit accessory request does not require apparel');

    const formalCandidates = selectFocusCandidates(fixtureProducts, formalSignals);
    assert(
      formalCandidates.length > 0 && formalCandidates.every((product) => ['Tops', 'Pants'].includes(product.category)),
      'Formal outfit candidates prioritize apparel over accessories'
    );

    const excluded = resolveExcludedIds(fixtureProducts, ['scarf-1'], 'pakaian kerja formal');
    assert(excluded.has('scarf-1'), 'Recent product IDs are excluded on a new request');
    const referenced = resolveExcludedIds(fixtureProducts, ['scarf-1'], 'produk tadi masih ada?');
    assert(referenced.size === 0, 'Reference to a previous product clears exclusions');

    const apparelValidation = validateRecommendations(
      ['scarf-1', 'top-1'],
      fixtureProducts,
      null,
      { requiresApparel: true }
    );
    assert(
      apparelValidation.products[0].id === 'top-1' && apparelValidation.products[1].id === 'scarf-1',
      'Validation puts apparel before complementary items'
    );

    const accessoryOnly = validateRecommendations(
      ['scarf-1'],
      fixtureProducts,
      null,
      { requiresApparel: true }
    );
    assert(accessoryOnly.hadInvalid === true, 'Accessory-only outfit response is rejected');

    const excludedValidation = validateRecommendations(
      ['top-1'],
      fixtureProducts,
      null,
      { excludeIds: new Set(['top-1']) }
    );
    assert(excludedValidation.hadInvalid === true, 'Validation rejects excluded product IDs');

    console.log('\n--- Authentication ---');
    const login = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'buyer1@hearts.id', password: 'password123' },
    });
    assert(login.status === 200 && login.body.data.token, 'Login buyer1 returns a token');
    const token = login.body.data.token;
    const headers = { Authorization: `Bearer ${token}` };

    const tooManyExclusions = await request('/api/ai/stylist-chat', {
      method: 'POST',
      headers,
      body: {
        message: 'Outfit kerja formal',
        excludeProductIds: ['1', '2', '3', '4', '5', '6', '7'],
      },
    });
    assert(tooManyExclusions.status === 400, 'Stylist rejects more than 6 excluded product IDs');

    const availableProducts = await prisma.product.findMany({
      where: { status: 'AVAILABLE' },
      select: { id: true, priceIdr: true, title: true, category: true },
    });
    const availableIds = new Set(availableProducts.map((product) => product.id));
    const priceById = new Map(availableProducts.map((product) => [product.id, Number(product.priceIdr)]));

    console.log('\n--- In-Scope Styling + Budget ---');
    const first = await request('/api/ai/stylist-chat', {
      method: 'POST',
      headers,
      body: { message: 'Aku cari outfit kuliah santai tapi tetap rapi, budget di bawah 1 juta. Ada rekomendasi?' },
    });
    assert(first.status === 200, 'POST /api/ai/stylist-chat returns 200');
    assert(first.body.data.intent === 'STYLING', 'Intent is STYLING');
    assert(typeof first.body.data.reply === 'string' && first.body.data.reply.length > 0, 'Reply is a non-empty string');
    assert(typeof first.body.data.isFallback === 'boolean', 'isFallback is a boolean');
    assert(Array.isArray(first.body.data.recommendedProducts), 'recommendedProducts is an array');
    assert(
      first.body.data.recommendedProducts.every((product) => availableIds.has(product.id)),
      'All recommended products exist in the available catalog'
    );
    assert(
      first.body.data.recommendedProducts.every((product) => Number(product.priceIdr) <= 1000000),
      'All recommended products respect the budget'
    );
    assert(
      first.body.data.recommendedProducts.every((product) => priceById.get(product.id) === Number(product.priceIdr)),
      'Recommended prices match the database'
    );

    console.log('\n--- Follow-Up With History ---');
    const second = await request('/api/ai/stylist-chat', {
      method: 'POST',
      headers,
      body: {
        message: 'Yang lebih murah dong',
        history: [
          {
            role: 'user',
            content: 'Aku cari outfit kuliah santai tapi tetap rapi, budget di bawah 1 juta. Ada rekomendasi?',
          },
          { role: 'assistant', content: first.body.data.reply },
        ],
      },
    });
    assert(second.status === 200, 'Follow-up request returns 200');
    assert(second.body.data.intent === 'STYLING', 'Follow-up keeps STYLING intent');
    assert(typeof second.body.data.reply === 'string' && second.body.data.reply.length > 0, 'Follow-up reply is non-empty');
    assert(
      second.body.data.recommendedProducts.every((product) => Number(product.priceIdr) <= 1000000),
      'Follow-up recommendations stay within inherited budget'
    );

    console.log('\n--- Formal Work Outfit Overrides Casual History ---');
    const formal = await request('/api/ai/stylist-chat', {
      method: 'POST',
      headers,
      body: {
        message: 'Aku butuh pakaian kerja formal, budget di bawah 1 juta',
        history: [
          { role: 'user', content: 'Aku cari outfit kuliah santai' },
          { role: 'assistant', content: 'Pilih kaos dan celana santai yang nyaman.' },
        ],
      },
    });
    assert(formal.status === 200, 'Formal work request returns 200');
    assert(formal.body.data.intent === 'STYLING', 'Formal work request keeps STYLING intent');
    assert(formal.body.data.recommendedProducts.length > 0, 'Formal work request returns apparel recommendations');
    assert(
      formal.body.data.recommendedProducts.every((product) => !['Accessories', 'Bags'].includes(product.category)),
      'Formal work recommendations exclude accessory-only products'
    );

    console.log('\n--- Out-of-Scope Guard ---');
    const outOfScope = await request('/api/ai/stylist-chat', {
      method: 'POST',
      headers,
      body: { message: 'Cara top up Hearts Pay gimana?' },
    });
    assert(outOfScope.status === 200, 'Out-of-scope request returns 200');
    assert(outOfScope.body.data.intent === 'OUT_OF_SCOPE', 'Intent is OUT_OF_SCOPE');
    assert(outOfScope.body.data.recommendedProducts.length === 0, 'Out-of-scope response has no product cards');

    console.log('\n--- No-Match Budget ---');
    const noMatch = await request('/api/ai/stylist-chat', {
      method: 'POST',
      headers,
      body: { message: 'Outfit pesta dengan budget di bawah Rp100.000' },
    });
    assert(noMatch.status === 200, 'No-match request returns 200');
    assert(noMatch.body.data.intent === 'STYLING', 'No-match keeps STYLING intent');
    assert(noMatch.body.data.recommendedProducts.length === 0, 'No-match does not force unrelated products');

    await request('/api/auth/logout', { method: 'POST', headers });
  } catch (error) {
    console.error('Fatal test error:', error);
    process.exitCode = 1;
  } finally {
    if (server) {
      await new Promise((resolve) => server.close(resolve));
    }
    await prisma.$disconnect();
  }

  console.log('\n=============================================');
  console.log(`AI Stylist Test Summary: ${passed} passed, ${failed} failed.`);
  if (failed === 0) {
    console.log('All AI Stylist checks passed.');
  } else {
    console.error(`${failed} AI Stylist checks failed.`);
  }
  console.log('=============================================');
}

runTests();
