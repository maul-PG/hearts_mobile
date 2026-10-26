/**
 * Verification for the two perception features:
 *   - Smart Price Estimator (POST /api/ai/price-estimate)
 *   - Visual search        (POST /api/ai/visual-search)
 *
 * The price must come from catalog comparables, never from the language model,
 * so most assertions compare the HTTP response with the deterministic service.
 *
 * Run: node scripts/verification/test-pricing-visual.js
 */

const app = require('../../src/index');
const prisma = require('../../src/config/prisma');
const { buildPriceEstimate, deriveStyleTags } = require('../../src/services/pricing.service');
const { loadIndex } = require('../../src/services/visualSearch.service');

let server;
let baseUrl;
let passed = 0;
let failed = 0;

function assert(condition, message) {
  if (condition) {
    console.log(`  [PASS] ${message}`);
    passed += 1;
  } else {
    console.error(`  [FAIL] ${message}`);
    failed += 1;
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
  const json = await response.json().catch(() => ({}));
  return { status: response.status, body: json, data: json.data };
}

async function uploadImage(path, buffer, mimeType, token) {
  const form = new FormData();
  form.append('image', new Blob([buffer], { type: mimeType }), 'query.jpg');

  const response = await fetch(`${baseUrl}${path}`, {
    method: 'POST',
    headers: { Authorization: `Bearer ${token}` },
    body: form,
  });
  const json = await response.json().catch(() => ({}));
  return { status: response.status, body: json, data: json.data };
}

async function login(email, password) {
  const response = await request('/api/auth/login', {
    method: 'POST',
    body: { identifier: email, password },
  });
  if (response.status !== 200 || !response.data?.token) {
    throw new Error(`Login failed for ${email}: ${response.status}`);
  }
  return response.data.token;
}

async function runTests() {
  await new Promise((resolve) => {
    server = app.listen(0, () => {
      baseUrl = `http://localhost:${server.address().port}`;
      resolve();
    });
  });

  try {
    const token = await login('seller1@hearts.id', 'password123');
    const headers = { Authorization: `Bearer ${token}` };

    const catalog = await prisma.product.findMany({
      where: { status: 'AVAILABLE' },
      select: {
        id: true,
        title: true,
        category: true,
        size: true,
        conditionRating: true,
        priceIdr: true,
        styleTags: true,
        imageUrl: true,
      },
    });
    assert(catalog.length > 0, `Catalog loaded (${catalog.length} AVAILABLE products)`);

    console.log('\n--- Price Estimator: Contract ---');

    const draft = {
      title: 'Black Burberry Leather Jacket',
      category: 'Outerwear',
      size: 'M',
      conditionRating: 'Used - Very Good',
      brand: 'Burberry',
    };

    const unauthorized = await request('/api/ai/price-estimate', {
      method: 'POST',
      body: draft,
    });
    assert(unauthorized.status === 401, 'Price estimate requires authentication');

    const invalid = await request('/api/ai/price-estimate', {
      method: 'POST',
      headers,
      body: { ...draft, title: '' },
    });
    assert(invalid.status === 400, 'Empty title is rejected with 400');

    const first = await request('/api/ai/price-estimate', {
      method: 'POST',
      headers,
      body: draft,
    });
    assert(first.status === 200, 'Valid draft returns 200');
    assert(Number.isFinite(first.data?.suggestedPriceIdr), 'suggestedPriceIdr is a number');
    assert(first.data.suggestedPriceIdr > 0, 'suggestedPriceIdr is positive');
    assert(
      first.data.lowIdr <= first.data.suggestedPriceIdr &&
        first.data.suggestedPriceIdr <= first.data.highIdr,
      'Suggested price sits inside the reported range'
    );
    assert(first.data.method === 'COMPARABLES', 'Comparable method was used');
    assert(
      Array.isArray(first.data.comparables) && first.data.comparables.length >= 3,
      `At least 3 comparables returned (${first.data.comparables?.length ?? 0})`
    );
    assert(
      first.data.comparables.every((entry) => entry.similarity > 0),
      'Every comparable has a positive similarity score'
    );

    console.log('\n--- Price Estimator: Grounding ---');

    const expected = buildPriceEstimate(
      {
        id: null,
        title: draft.title,
        category: draft.category,
        size: draft.size,
        conditionRating: draft.conditionRating,
        styleTags: deriveStyleTags({
          title: draft.title,
          brand: draft.brand,
          category: draft.category,
        }),
      },
      catalog
    );
    assert(
      first.data.suggestedPriceIdr === expected.suggestedPriceIdr,
      'HTTP price equals the deterministic comparable estimate'
    );

    const second = await request('/api/ai/price-estimate', {
      method: 'POST',
      headers,
      body: draft,
    });
    assert(
      second.data.suggestedPriceIdr === first.data.suggestedPriceIdr,
      'Repeated call returns the identical price (no model randomness)'
    );

    const excluded = catalog[0];
    const withExclusion = await request('/api/ai/price-estimate', {
      method: 'POST',
      headers,
      body: {
        title: excluded.title,
        category: excluded.category,
        size: excluded.size,
        conditionRating: excluded.conditionRating,
        styleTags: excluded.styleTags,
        excludeProductId: excluded.id,
      },
    });
    assert(withExclusion.status === 200, 'Estimate with excludeProductId returns 200');
    assert(
      !withExclusion.data.comparables.some((entry) => entry.id === excluded.id),
      'Excluded product never appears as its own comparable'
    );

    console.log('\n--- Listing Generator: Price Handoff ---');
    const listing = await request('/api/ai/generate-listing', {
      method: 'POST',
      headers,
      body: {
        title: draft.title,
        category: draft.category,
        size: draft.size,
        conditionRating: draft.conditionRating,
        brand: draft.brand,
      },
    });
    assert(listing.status === 200, 'generate-listing returns 200');
    assert(
      typeof listing.data?.description === 'string' && listing.data.description.length > 20,
      'Listing description is non-empty'
    );
    assert(
      listing.data?.suggestedPriceIdr === listing.data?.pricing?.suggestedPriceIdr,
      'Listing price is copied from the pricing block, not generated'
    );
    assert(
      Array.isArray(listing.data?.styleTags) && listing.data.styleTags.length > 0,
      'Listing style tags are present'
    );

    console.log('\n--- Visual Search ---');

    const noFile = await request('/api/ai/visual-search', { method: 'POST', headers });
    assert(noFile.status === 400, 'Visual search without a file returns 400');

    const index = await loadIndex();
    assert(index.items.length > 0, `Embedding index loaded (${index.items.length} items)`);

    const target = catalog.find((product) => product.imageUrl?.includes('/upload/'));
    assert(Boolean(target), 'A catalog product with a Cloudinary image exists');

    const imageResponse = await fetch(target.imageUrl);
    const imageBuffer = Buffer.from(await imageResponse.arrayBuffer());
    const mimeType = (imageResponse.headers.get('content-type') || 'image/jpeg').split(';')[0];

    const search = await uploadImage('/api/ai/visual-search', imageBuffer, mimeType, token);
    assert(search.status === 200, 'Visual search returns 200 for a catalog photo');
    assert(
      Array.isArray(search.data?.matches) && search.data.matches.length > 0,
      `Matches returned (${search.data?.matches?.length ?? 0})`
    );
    assert(
      search.data.matches[0].id === target.id,
      'Top match is the product the photo belongs to'
    );
    assert(
      search.data.matches[0].similarity > 0.5,
      `Top similarity is high (${search.data.matches[0].similarity})`
    );
    assert(
      search.data.matches.every((match) => Number.isFinite(match.priceIdr) && match.priceIdr > 0),
      'Every match carries a usable price'
    );

    const sortedDescending = search.data.matches.every(
      (match, position) =>
        position === 0 || search.data.matches[position - 1].similarity >= match.similarity
    );
    assert(sortedDescending, 'Matches are ordered by descending similarity');

    assert(
      Object.prototype.hasOwnProperty.call(search.data, 'analysis'),
      'Visual search response includes an analysis field'
    );
    const analysis = search.data.analysis;
    assert(
      analysis === null ||
        (typeof analysis === 'object' &&
          typeof analysis.outfitSummary === 'string' &&
          Array.isArray(analysis.items) &&
          Array.isArray(analysis.searchKeywords)),
      'Visual analysis has the expected shape when present'
    );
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
  console.log(`Pricing & Visual Search: ${passed} passed, ${failed} failed.`);
  console.log('=============================================');
}

runTests();
