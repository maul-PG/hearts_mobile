const app = require('../../src/index');
const prisma = require('../../src/config/prisma');
const {
  detectOutOfScope,
  extractStylistSignals,
  looksLikeGibberish,
  parseBudget,
  parseSize,
  repairRecommendations,
  resolveExcludedIds,
  selectFocusCandidates,
} = require('../../src/utils/stylistCatalog.util');

let server;
let baseUrl;
let passed = 0;
let failed = 0;
let fallbackHits = 0;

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
    assert(looksLikeGibberish('sakjfqwufbq') === true, 'looksLikeGibberish flags keyboard mashing');
    assert(looksLikeGibberish('outfit outerwear buat malam') === false, 'looksLikeGibberish allows real sentences');

    const invalid = repairRecommendations(['not-a-real-id'], [], {});
    assert(invalid.products.length === 0 && invalid.droppedCount === 1, 'repairRecommendations drops unknown IDs');

    const fixtureProducts = [
      { id: 'top-1', title: 'White Formal Shirt', description: 'Rapi untuk kantor', category: 'Tops', size: 'M', conditionRating: 'Excellent', styleTags: ['formal'], priceIdr: 500000, createdAt: new Date('2026-01-01') },
      { id: 'pants-1', title: 'Tailored Office Trousers', description: 'Potongan rapi', category: 'Pants', size: 'M', conditionRating: 'Good', styleTags: ['formal'], priceIdr: 600000, createdAt: new Date('2026-01-02') },
      { id: 'scarf-1', title: 'Silk Scarf', description: 'Aksesori pelengkap', category: 'Accessories', size: 'One Size', conditionRating: 'Mint', styleTags: ['silk'], priceIdr: 300000, createdAt: new Date('2026-01-03') },
      { id: 'bag-1', title: 'Leather Tote', description: 'Tas kerja', category: 'Bags', size: 'One Size', conditionRating: 'Good', styleTags: ['classic'], priceIdr: 700000, createdAt: new Date('2026-01-04') },
      { id: 'coat-1', title: 'Wool Overcoat', description: 'Mantel musim dingin', category: 'Outerwear', size: 'L', conditionRating: 'Excellent', styleTags: ['wool'], priceIdr: 900000, createdAt: new Date('2026-01-05') },
    ];

    const kept = repairRecommendations(['top-1', 'top-1', 'bag-1', 'ghost'], fixtureProducts, {});
    assert(kept.products.length === 2, 'repairRecommendations dedupes and keeps valid IDs');
    assert(kept.droppedCount === 2, 'repairRecommendations counts dropped IDs');

    const capped = repairRecommendations(['top-1', 'pants-1', 'coat-1', 'bag-1'], fixtureProducts, {});
    assert(capped.products.length === 3 && capped.droppedCount === 1, 'repairRecommendations caps at three items');

    const excludedRepair = repairRecommendations(['top-1'], fixtureProducts, { excludeIds: new Set(['top-1']) });
    assert(excludedRepair.products.length === 0, 'repairRecommendations drops excluded IDs');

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
      formalCandidates.length > 0 &&
        formalCandidates.every((product) => !['Bags', 'Accessories'].includes(product.category)),
      'Formal outfit candidates prioritize apparel over accessories'
    );

    const excluded = resolveExcludedIds(fixtureProducts, ['scarf-1'], 'pakaian kerja formal');
    assert(excluded.has('scarf-1'), 'Recent product IDs are excluded on a new request');
    const referenced = resolveExcludedIds(fixtureProducts, ['scarf-1'], 'produk tadi masih ada?');
    assert(referenced.size === 0, 'Reference to a previous product clears exclusions');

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

    const askStylist = async (message, history) => {
      const response = await request('/api/ai/stylist-chat', {
        method: 'POST',
        headers,
        body: { message, ...(history ? { history } : {}) },
      });
      const data = response.body?.data || {};
      if (data.source === 'fallback') fallbackHits++;
      return { status: response.status, data };
    };

    const assertGrounded = (data, label) => {
      const products = data.recommendedProducts || [];
      assert(
        products.every((product) => availableIds.has(product.id)),
        `${label}: every recommended product exists in the catalog`
      );
      assert(
        products.every((product) => priceById.get(product.id) === Number(product.priceIdr)),
        `${label}: prices match the database`
      );
      assert(products.length <= 3, `${label}: at most three products`);
    };

    console.log('\n--- Live Gemini Connectivity ---');
    const greeting = await askStylist('halo aku ganteng ga');
    assert(greeting.status === 200, 'Small-talk message returns 200');
    assert(greeting.data.source === 'gemini', 'Small talk is answered by Gemini, not the fallback');
    assert(typeof greeting.data.reply === 'string' && greeting.data.reply.length > 0, 'Small talk reply is non-empty');
    assert(
      ['SMALL_TALK', 'ADVISE', 'OUT_OF_SCOPE'].includes(greeting.data.intent),
      'Small talk is not forced into a product recommendation'
    );
    assert(greeting.data.recommendedProducts.length === 0, 'Small talk shows no product cards');

    console.log('\n--- Gibberish Is Refused ---');
    const gibberish = await askStylist('sakjfqwufbq');
    assert(gibberish.status === 200, 'Gibberish message returns 200');
    assert(gibberish.data.intent === 'CLARIFY', 'Gibberish is classified as CLARIFY');
    assert(gibberish.data.recommendedProducts.length === 0, 'Gibberish shows no product cards');

    console.log('\n--- Trend Advice Without Forced Products ---');
    const trend = await askStylist('aku butuh stylish trend sekarang');
    assert(trend.status === 200, 'Trend question returns 200');
    assert(trend.data.source === 'gemini', 'Trend question is answered by Gemini');
    assert(
      ['ADVISE', 'RECOMMEND'].includes(trend.data.intent),
      'Trend question resolves to ADVISE or RECOMMEND'
    );
    assertGrounded(trend.data, 'Trend question');

    console.log('\n--- Recommendation Stays Grounded ---');
    const outerwear = await askStylist('outerwear vintage buat malam');
    assert(outerwear.status === 200, 'Outerwear request returns 200');
    assert(outerwear.data.source === 'gemini', 'Outerwear request is answered by Gemini');
    assert(outerwear.data.recommendedProducts.length > 0, 'Outerwear request returns products');
    assertGrounded(outerwear.data, 'Outerwear');

    console.log('\n--- Budget Is A Preference, Not A Wall ---');
    const budget = await askStylist('Outfit kuliah santai di bawah 1 juta');
    assert(budget.status === 200, 'Budget request returns 200');
    assertGrounded(budget.data, 'Budget request');
    if (budget.data.recommendedProducts.length > 0) {
      assert(
        budget.data.recommendedProducts.some((product) => Number(product.priceIdr) <= 1000000),
        'Budget request surfaces at least one item within budget'
      );
    }

    console.log('\n--- Follow-Up With History ---');
    const followUp = await askStylist('Yang lebih murah dong', [
      { role: 'user', content: 'Outfit kuliah santai di bawah 1 juta' },
      { role: 'assistant', content: budget.data.reply },
    ]);
    assert(followUp.status === 200, 'Follow-up request returns 200');
    assert(typeof followUp.data.reply === 'string' && followUp.data.reply.length > 0, 'Follow-up reply is non-empty');
    assertGrounded(followUp.data, 'Follow-up');

    console.log('\n--- Out-of-Scope Guard ---');
    const outOfScope = await askStylist('Cara top up Hearts Pay gimana?');
    assert(outOfScope.status === 200, 'Out-of-scope request returns 200');
    assert(outOfScope.data.intent === 'OUT_OF_SCOPE', 'Intent is OUT_OF_SCOPE');
    assert(outOfScope.data.recommendedProducts.length === 0, 'Out-of-scope response has no product cards');

    await request('/api/auth/logout', { method: 'POST', headers });

    console.log('\n--- Fallback Health ---');
    assert(fallbackHits === 0, 'No stylist response fell back to the offline template');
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
