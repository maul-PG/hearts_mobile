const http = require('http');
const assert = require('assert');
const app = require('../../src/index');
const prisma = require('../../src/config/prisma');

let server;
let baseUrl;

async function request(path, options = {}) {
  const url = `${baseUrl}${path}`;
  const method = options.method || 'GET';
  const headers = options.headers || {};
  let body = options.body;

  if (body && typeof body === 'object') {
    headers['Content-Type'] = 'application/json';
    body = JSON.stringify(body);
  }

  const response = await fetch(url, { method, headers, body });
  let data = null;
  try {
    data = await response.json();
  } catch (_) {
    data = null;
  }

  return { status: response.status, data };
}

async function login(identifier) {
  const res = await request('/api/auth/login', {
    method: 'POST',
    body: { identifier, password: 'password123' },
  });
  assert.strictEqual(res.status, 200, `Login ${identifier} failed`);
  return res.data.data.token;
}

const auth = (token) => ({ Authorization: `Bearer ${token}` });

async function run() {
  console.log('Starting Auction / Timed Drop Bid Verification Suite...\n');

  await new Promise((resolve) => {
    server = http.createServer(app);
    server.listen(0, () => {
      baseUrl = `http://localhost:${server.address().port}`;
      console.log(`Test server running on ${baseUrl}\n`);
      resolve();
    });
  });

  let passed = 0;
  let failed = 0;

  function pass(message) {
    passed++;
    console.log(`  [PASS] ${message}`);
  }

  function fail(message, error) {
    failed++;
    console.error(`  [FAIL] ${message}`, error);
  }

  try {
    const sellerToken = await login('seller1@hearts.id');
    const buyerToken = await login('buyer1@hearts.id');
    const adminToken = await login('admin@hearts.id');
    pass('Seller, buyer, and admin login succeeded');

    const createProduct = await request('/api/products', {
      method: 'POST',
      headers: auth(sellerToken),
      body: {
        title: `Auction Verification Jacket ${Date.now()}`,
        description: 'Verification product for auction flow.',
        category: 'Tops',
        size: 'M',
        conditionRating: 'Used - Very Good',
        priceIdr: 100000,
        styleTags: ['Verification', 'Auction'],
        imageUrl: 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800',
      },
    });
    assert.strictEqual(createProduct.status, 201, 'Product creation failed');
    const productId = createProduct.data.data.product.id;
    pass('Seller created an auction candidate product');

    const sellerBidOnOwnProduct = await request('/api/auctions', {
      method: 'POST',
      headers: auth(sellerToken),
      body: { productId, proposedStartPrice: 100000 },
    });
    assert.strictEqual(sellerBidOnOwnProduct.status, 201, 'Auction request failed');
    const auctionId = sellerBidOnOwnProduct.data.data.auction.id;
    assert.strictEqual(sellerBidOnOwnProduct.data.data.auction.status, 'PENDING');
    pass('Seller submitted auction request with PENDING status');

    const adminPending = await request('/api/admin/auctions?status=PENDING', {
      headers: auth(adminToken),
    });
    assert.strictEqual(adminPending.status, 200);
    assert(
      adminPending.data.data.auctions.some((a) => a.id === auctionId),
      'Pending auction not visible to admin'
    );
    pass('Admin can see the pending auction request');

    const startsAt = new Date(Date.now() - 60 * 1000).toISOString();
    const endsAt = new Date(Date.now() + 10 * 60 * 1000).toISOString();

    const approve = await request(`/api/admin/auctions/${auctionId}`, {
      method: 'PATCH',
      headers: auth(adminToken),
      body: {
        action: 'approve',
        startingPriceIdr: 100000,
        bidIncrementIdr: 10000,
        startsAtUtc: startsAt,
        endsAtUtc: endsAt,
      },
    });
    assert.strictEqual(approve.status, 200, 'Admin approval failed');
    assert.strictEqual(approve.data.data.auction.status, 'ACTIVE');
    pass('Admin approved auction and it became ACTIVE');

    const publicDetail = await request(`/api/auctions/${auctionId}`);
    assert.strictEqual(publicDetail.status, 200);
    assert.strictEqual(publicDetail.data.data.auction.minimumNextBid, 100000);
    pass('Public auction detail exposes the correct minimum bid');

    const lowBid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyerToken),
      body: { amountIdr: 90000 },
    });
    assert.strictEqual(lowBid.status, 400);
    assert.strictEqual(lowBid.data.error.code, 'BID_TOO_LOW');
    pass('Bid below starting price rejected with BID_TOO_LOW');

    const firstBid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyerToken),
      body: { amountIdr: 100000 },
    });
    assert.strictEqual(firstBid.status, 201, JSON.stringify(firstBid.data));
    assert.strictEqual(firstBid.data.data.auction.currentBidIdr, 100000);
    assert.strictEqual(firstBid.data.data.minimumNextBid, 110000);
    pass('Buyer placed the first valid bid');

    const underIncrement = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyerToken),
      body: { amountIdr: 105000 },
    });
    assert.strictEqual(underIncrement.status, 400);
    assert.strictEqual(underIncrement.data.error.code, 'BID_TOO_LOW');
    pass('Bid that ignores the fixed increment is rejected');

    const sellerBid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(sellerToken),
      body: { amountIdr: 110000 },
    });
    assert.strictEqual(sellerBid.status, 403);
    assert.strictEqual(sellerBid.data.error.code, 'CANNOT_BID_OWN_AUCTION');
    pass('Seller cannot bid on their own auction');

    const secondBid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyerToken),
      body: { amountIdr: 110000 },
    });
    assert.strictEqual(secondBid.status, 201);
    pass('Buyer raised their bid using the required increment');

    const close = await request(`/api/admin/auctions/${auctionId}/close`, {
      method: 'POST',
      headers: auth(adminToken),
    });
    assert.strictEqual(close.status, 200, JSON.stringify(close.data));
    assert.strictEqual(close.data.data.auction.status, 'PENDING_PAYMENT');
    assert.strictEqual(close.data.data.auction.winnerId != null, true);
    assert.strictEqual(close.data.data.auction.winningBidIdr, 110000);
    pass('Admin force-closed auction and winner is the highest bidder');

    const checkout = await request(`/api/auctions/${auctionId}/checkout`, {
      method: 'POST',
      headers: auth(buyerToken),
      body: { courierName: 'Reguler Kurir', shippingCostIdr: 0, currencyUsed: 'IDR' },
    });
    assert.strictEqual(checkout.status, 201, JSON.stringify(checkout.data));
    assert.strictEqual(checkout.data.data.order.amountIdr, 110000);
    assert.strictEqual(checkout.data.data.order.status, 'PAID_IN_ESCROW');
    pass('Auction winner paid through Hearts Pay escrow');

    const doubleCheckout = await request(`/api/auctions/${auctionId}/checkout`, {
      method: 'POST',
      headers: auth(buyerToken),
      body: { courierName: 'Reguler Kurir', shippingCostIdr: 0, currencyUsed: 'IDR' },
    });
    assert.strictEqual(doubleCheckout.status, 409);
    pass('Duplicate auction checkout is rejected');

    const stats = await request('/api/admin/stats', { headers: auth(adminToken) });
    assert.strictEqual(stats.status, 200);
    assert(stats.data.data.settledAuctions >= 1);
    pass('Admin dashboard stats reflect the settled auction');

    const forbidden = await request('/api/admin/stats', { headers: auth(buyerToken) });
    assert.strictEqual(forbidden.status, 403);
    assert.strictEqual(forbidden.data.error.code, 'FORBIDDEN_ADMIN');
    pass('Non-admin user is blocked from admin endpoints');

    console.log(`\nAuction verification completed: ${passed} passed, ${failed} failed.`);
  } catch (error) {
    fail('Auction verification suite crashed', error);
    console.error(error);
  } finally {
    if (server) {
      await new Promise((resolve) => server.close(resolve));
    }
    await prisma.$disconnect();
  }

  if (failed > 0) {
    process.exitCode = 1;
  }
}

run();
