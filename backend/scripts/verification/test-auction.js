require('dotenv').config();
const http = require('http');
const assert = require('assert');
const bcrypt = require('bcrypt');

const databaseUrl = process.env.DATABASE_URL || '';
if (!/(localhost|127\.0\.0\.1)/.test(databaseUrl)) {
  console.error('Refusing to run auction verification outside a local database.');
  console.error('Set DATABASE_URL to localhost/127.0.0.1 before running this script.');
  process.exit(1);
}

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
  assert.strictEqual(res.status, 200, `Login ${identifier} failed: ${JSON.stringify(res.data)}`);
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
  const createdProductIds = [];
  const createdUserIds = [];
  const createdAuctionIds = [];

  function pass(message) {
    passed++;
    console.log(`  [PASS] ${message}`);
  }

  function fail(message, error) {
    failed++;
    console.error(`  [FAIL] ${message}`, error);
  }

  async function createTempUser(label) {
    const suffix = `${Date.now()}${Math.floor(Math.random() * 10000)}`;
    const passwordHash = await bcrypt.hash('password123', 10);
    const user = await prisma.user.create({
      data: {
        fullName: `Auction Test ${label}`,
        username: `auction_${label}_${suffix}`.slice(0, 60),
        email: `auction.${label}.${suffix}@example.com`,
        passwordHash,
        walletBalance: 2000000,
      },
    });
    createdUserIds.push(user.id);
    return user;
  }

  async function createProduct(sellerToken, label, priceIdr = 500000) {
    const res = await request('/api/products', {
      method: 'POST',
      headers: auth(sellerToken),
      body: {
        title: `Auction Verification ${label} ${Date.now()}`,
        description: 'Verification product for auction flow.',
        category: 'Tops',
        size: 'M',
        conditionRating: 'Used - Very Good',
        priceIdr,
        styleTags: ['Verification', 'Auction'],
        imageUrl: 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800',
      },
    });
    assert.strictEqual(res.status, 201, `Product creation failed: ${JSON.stringify(res.data)}`);
    const productId = res.data.data.product.id;
    createdProductIds.push(productId);
    return productId;
  }

  async function createAuctionProduct(sellerToken, label, priceIdr = 500000) {
    const res = await request('/api/products', {
      method: 'POST',
      headers: auth(sellerToken),
      body: {
        title: `Auction Upload ${label} ${Date.now()}`,
        description: 'Product created directly for auction review.',
        category: 'Tops',
        size: 'M',
        conditionRating: 'Used - Very Good',
        priceIdr,
        styleTags: ['Verification', 'Auction'],
        imageUrl: 'https://images.unsplash.com/photo-1521572267360-ee0c2909d518?w=800',
        saleMode: 'AUCTION',
        proposedStartPrice: 150000,
        sellerNote: 'Auction-only upload test',
      },
    });
    assert.strictEqual(res.status, 201, `Auction product creation failed: ${JSON.stringify(res.data)}`);
    const productId = res.data.data.product.id;
    const auctionId = res.data.data.auction?.id;
    assert(auctionId, 'Auction-mode product creation did not create auction atomically');
    createdProductIds.push(productId);
    createdAuctionIds.push(auctionId);
    return { productId, auctionId };
  }

  async function requestAuction(sellerToken, productId, proposedStartPrice) {
    const res = await request('/api/auctions', {
      method: 'POST',
      headers: auth(sellerToken),
      body: { productId, proposedStartPrice, note: 'Verification auction request' },
    });
    assert.strictEqual(res.status, 201, `Auction request failed: ${JSON.stringify(res.data)}`);
    const auctionId = res.data.data.auction.id;
    createdAuctionIds.push(auctionId);
    return res.data.data.auction;
  }

  async function approveAuction(adminToken, auctionId, overrides = {}) {
    const now = Date.now();
    const res = await request(`/api/admin/auctions/${auctionId}`, {
      method: 'PATCH',
      headers: auth(adminToken),
      body: {
        action: 'approve',
        bidIncrementIdr: 10000,
        startsAtUtc: new Date(now - 60 * 1000).toISOString(),
        endsAtUtc: new Date(now + 60 * 1000).toISOString(),
        isRare: true,
        ...overrides,
      },
    });
    assert.strictEqual(res.status, 200, `Auction approval failed: ${JSON.stringify(res.data)}`);
    return res.data.data.auction;
  }

  async function rejectAuction(adminToken, auctionId, rejectionCode, isRare = true) {
    const res = await request(`/api/admin/auctions/${auctionId}`, {
      method: 'PATCH',
      headers: auth(adminToken),
      body: { action: 'reject', rejectionCode, isRare },
    });
    assert.strictEqual(res.status, 200, `Auction rejection failed: ${JSON.stringify(res.data)}`);
    return res.data.data.auction;
  }

  async function me(token) {
    const res = await request('/api/users/me', { headers: auth(token) });
    assert.strictEqual(res.status, 200, `Profile fetch failed: ${JSON.stringify(res.data)}`);
    return res.data.data;
  }

  try {
    const sellerToken = await login('seller1@hearts.id');
    const adminToken = await login('admin@hearts.id');
    const buyer1 = await createTempUser('b1');
    const buyer2 = await createTempUser('b2');
    const buyer3 = await createTempUser('b3');
    const buyer1Token = await login(buyer1.email);
    const buyer2Token = await login(buyer2.email);
    const buyer3Token = await login(buyer3.email);
    pass('Seller, admin, and temporary buyers are authenticated');

    const auctionUpload = await createAuctionProduct(sellerToken, 'Atomic');
    const catalogBeforeApproval = await request('/api/products');
    assert.strictEqual(catalogBeforeApproval.status, 200);
    assert(
      !catalogBeforeApproval.data.data.products.some((product) => product.id === auctionUpload.productId),
      'Pending auction product appeared in the public catalog'
    );
    pass('Auction product creation is atomic and pending product stays out of catalog');

    const noBidProductId = await createProduct(sellerToken, 'NoBid');
    const existingRequest = await request(`/api/products/${noBidProductId}/request-auction`, {
      method: 'POST',
      headers: auth(sellerToken),
      body: { proposedStartPrice: 80000, note: 'Barang katalog yang diajukan ke lelang.' },
    });
    assert.strictEqual(existingRequest.status, 201, JSON.stringify(existingRequest.data));
    const noBidAuction = existingRequest.data.data.auction;
    createdAuctionIds.push(noBidAuction.id);
    const sellerListingsDuringAuction = await request('/api/products/my-listings?status=AVAILABLE', {
      headers: auth(sellerToken),
    });
    assert.strictEqual(sellerListingsDuringAuction.status, 200);
    assert(!sellerListingsDuringAuction.data.data.products.some((product) => product.id === noBidProductId));
    const catalogDuringAuction = await request('/api/products');
    assert(!catalogDuringAuction.data.data.products.some((product) => product.id === noBidProductId));
    pass('Existing catalog product can be submitted for auction and leaves direct sales');

    await approveAuction(adminToken, noBidAuction.id, {
      startsAtUtc: new Date(Date.now() - 120000).toISOString(),
      endsAtUtc: new Date(Date.now() + 60000).toISOString(),
    });
    await prisma.auction.update({
      where: { id: noBidAuction.id },
      data: { endsAtUtc: new Date(Date.now() - 1000) },
    });
    const noBidSync = await request('/api/auctions?status=all');
    assert.strictEqual(noBidSync.status, 200);
    const noBidExpired = await prisma.auction.findUnique({ where: { id: noBidAuction.id } });
    const noBidProduct = await prisma.product.findUnique({ where: { id: noBidProductId } });
    assert.strictEqual(noBidExpired.status, 'EXPIRED');
    assert.strictEqual(noBidProduct.status, 'AVAILABLE');
    const catalogAfterExpiry = await request('/api/products');
    assert(catalogAfterExpiry.data.data.products.some((product) => product.id === noBidProductId));
    pass('Auction expiring without bids returns product to the public catalog');

    const existingResubmit = await request(`/api/products/${noBidProductId}/request-auction`, {
      method: 'POST',
      headers: auth(sellerToken),
      body: { proposedStartPrice: 90000 },
    });
    assert.strictEqual(existingResubmit.status, 201, JSON.stringify(existingResubmit.data));
    assert.strictEqual(existingResubmit.data.data.auction.id, noBidAuction.id);
    assert.strictEqual(existingResubmit.data.data.auction.resubmitCount, 1);
    pass('Re-requesting an expired auction reuses its session and counts as resubmit');

    const productId = await createProduct(sellerToken, 'Main', 500000);
    const bundleProductId = await createProduct(sellerToken, 'Bundle', 300000);
    const selfCheckout = await request('/api/orders/checkout', {
      method: 'POST',
      headers: auth(sellerToken),
      body: { productId, courierName: 'Reguler Kurir', shippingCostIdr: 0, currencyUsed: 'IDR' },
    });
    assert.strictEqual(selfCheckout.status, 403);
    assert.strictEqual(selfCheckout.data.error.code, 'CANNOT_BUY_OWN_PRODUCT');
    pass('C2C seller cannot buy own direct listing');
    const auction = await requestAuction(sellerToken, productId, 100000);
    const auctionId = auction.id;

    assert.strictEqual(auction.status, 'PENDING');
    pass('Seller submitted auction request with PENDING status');

    const hiddenBeforeApproval = await request('/api/auctions?status=all');
    assert.strictEqual(hiddenBeforeApproval.status, 200);
    assert(
      !hiddenBeforeApproval.data.data.auctions.some((item) => item.id === auctionId),
      'PENDING auction leaked into the public feed'
    );
    pass('Public feed hides PENDING auction requests');

    const approved = await approveAuction(adminToken, auctionId, { startingPriceIdr: 999999 });
    assert.strictEqual(approved.status, 'ACTIVE');
    assert.strictEqual(approved.startingPriceIdr, 100000);
    pass('Admin approval uses seller proposal and ignores overridden price');

    const rejectApproved = await request(`/api/admin/auctions/${auctionId}`, {
      method: 'PATCH',
      headers: auth(adminToken),
      body: { action: 'reject', rejectionCode: 'OTHER' },
    });
    assert.strictEqual(rejectApproved.status, 409);
    assert.strictEqual(rejectApproved.data.error.code, 'AUCTION_NOT_PENDING');
    pass('Only PENDING auctions can be rejected');

    const normalCheckoutGuard = await request('/api/orders/checkout', {
      method: 'POST',
      headers: auth(buyer1Token),
      body: { productId, courierName: 'Reguler Kurir', shippingCostIdr: 0, currencyUsed: 'IDR' },
    });
    assert.strictEqual(normalCheckoutGuard.status, 409);
    assert.strictEqual(normalCheckoutGuard.data.error.code, 'AUCTION_LOCKED');
    pass('Normal single checkout is blocked while auction is locked');

    const bundleGuard = await request('/api/orders/bundle-checkout', {
      method: 'POST',
      headers: auth(buyer1Token),
      body: {
        productIds: [productId, bundleProductId],
        courierName: 'Reguler Kurir',
        shippingCostIdr: 0,
        currencyUsed: 'IDR',
      },
    });
    assert.strictEqual(bundleGuard.status, 409);
    assert.strictEqual(bundleGuard.data.error.code, 'AUCTION_LOCKED');
    pass('Bundle checkout is blocked while an auction product is included');

    const conversationRes = await request('/api/chat/conversations', {
      method: 'POST',
      headers: auth(buyer1Token),
      body: { productId },
    });
    assert.strictEqual(conversationRes.status, 200, JSON.stringify(conversationRes.data));
    const conversationId = conversationRes.data.data.conversation.id;

    const offerGuard = await request(`/api/chat/conversations/${conversationId}/offer`, {
      method: 'POST',
      headers: auth(buyer1Token),
      body: { offerPriceIdr: 400000 },
    });
    assert.strictEqual(offerGuard.status, 409);
    assert.strictEqual(offerGuard.data.error.code, 'AUCTION_LOCKED');
    pass('Chat offers are blocked while the product is auction-locked');

    const detailBefore = await request(`/api/auctions/${auctionId}`);
    assert.strictEqual(detailBefore.status, 200);
    assert.strictEqual(detailBefore.data.data.auction.minimumNextBid, 100000);
    assert.strictEqual(detailBefore.data.data.auction.heldAmountIdr, 0);
    pass('Public auction detail exposes the correct minimum bid');

    const lowBid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyer1Token),
      body: { amountIdr: 90000 },
    });
    assert.strictEqual(lowBid.status, 400);
    assert.strictEqual(lowBid.data.error.code, 'BID_TOO_LOW');
    pass('Bid below starting price rejected with BID_TOO_LOW');

    const firstBid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyer1Token),
      body: { amountIdr: 100000 },
    });
    assert.strictEqual(firstBid.status, 201, JSON.stringify(firstBid.data));
    assert.strictEqual(firstBid.data.data.auction.currentBidIdr, 100000);
    assert.strictEqual(firstBid.data.data.auction.heldAmountIdr, 100000);
    assert.strictEqual(firstBid.data.data.walletBalance, 1900000);
    assert.strictEqual(firstBid.data.data.extended, true);
    assert.strictEqual(firstBid.data.data.auction.antiSnipingExtensions, 1);
    pass('First bid holds funds and triggers anti-sniping extension');

    const buyer1AfterFirstBid = await me(buyer1Token);
    assert.strictEqual(buyer1AfterFirstBid.walletBalance, 1900000);
    pass('Buyer wallet reflects the first auction hold');

    const underIncrement = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyer1Token),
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

    const raiseBid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyer1Token),
      body: { amountIdr: 110000 },
    });
    assert.strictEqual(raiseBid.status, 201, JSON.stringify(raiseBid.data));
    assert.strictEqual(raiseBid.data.data.auction.heldAmountIdr, 110000);
    assert.strictEqual(raiseBid.data.data.walletBalance, 1890000);
    pass('Same bidder only holds the delta when raising a bid');

    const outbid = await request(`/api/auctions/${auctionId}/bids`, {
      method: 'POST',
      headers: auth(buyer2Token),
      body: { amountIdr: 120000 },
    });
    assert.strictEqual(outbid.status, 201, JSON.stringify(outbid.data));
    assert.strictEqual(outbid.data.data.auction.heldAmountIdr, 120000);
    assert.strictEqual(outbid.data.data.walletBalance, 1880000);

    const buyer1AfterOutbid = await me(buyer1Token);
    const buyer2AfterOutbid = await me(buyer2Token);
    assert.strictEqual(buyer1AfterOutbid.walletBalance, 2000000);
    assert.strictEqual(buyer2AfterOutbid.walletBalance, 1880000);
    pass('Outbid buyer is refunded and new bidder funds are held');

    const close = await request(`/api/admin/auctions/${auctionId}/close`, {
      method: 'POST',
      headers: auth(adminToken),
    });
    assert.strictEqual(close.status, 200, JSON.stringify(close.data));
    assert.strictEqual(close.data.data.auction.status, 'PENDING_PAYMENT');
    assert.strictEqual(close.data.data.auction.winnerId, buyer2.id);
    assert.strictEqual(close.data.data.auction.winningBidIdr, 120000);
    assert.strictEqual(close.data.data.auction.heldAmountIdr, 120000);
    pass('Force-close selects the highest bidder and keeps funds held');

    const productAfterClose = await request(`/api/products/${productId}`);
    assert.strictEqual(productAfterClose.status, 200, JSON.stringify(productAfterClose.data));
    assert.strictEqual(productAfterClose.data.data.product.priceIdr, 500000);
    pass('Finalizing an auction does not overwrite the product listing price');

    const checkout = await request(`/api/auctions/${auctionId}/checkout`, {
      method: 'POST',
      headers: auth(buyer2Token),
      body: { courierName: 'Reguler Kurir', shippingCostIdr: 10000, currencyUsed: 'IDR' },
    });
    assert.strictEqual(checkout.status, 201, JSON.stringify(checkout.data));
    assert.strictEqual(checkout.data.data.order.amountIdr, 120000);
    assert.strictEqual(checkout.data.data.order.netPaidIdr, 130000);
    assert.strictEqual(checkout.data.data.order.status, 'PAID_IN_ESCROW');
    assert.strictEqual(checkout.data.data.walletBalance, 1870000);
    const order = await prisma.order.findUnique({ where: { id: checkout.data.data.order.id } });
    assert.strictEqual(order.auctionId, auctionId);
    pass('Auction winner pays through Hearts Pay escrow and order links the auction');

    const doubleCheckout = await request(`/api/auctions/${auctionId}/checkout`, {
      method: 'POST',
      headers: auth(buyer2Token),
      body: { courierName: 'Reguler Kurir', shippingCostIdr: 0, currencyUsed: 'IDR' },
    });
    assert.strictEqual(doubleCheckout.status, 409);
    pass('Duplicate auction checkout is rejected');

    const settledDetail = await request(`/api/auctions/${auctionId}`);
    assert.strictEqual(settledDetail.data.data.auction.status, 'SETTLED');
    assert.strictEqual(settledDetail.data.data.auction.heldAmountIdr, 0);
    pass('Settled auction releases the hold');

    const resubmitProductId = await createProduct(sellerToken, 'Resubmit', 450000);
    const resubmitAuction = await requestAuction(sellerToken, resubmitProductId, 300000);
    const resubmitAuctionId = resubmitAuction.id;

    const rejected = await rejectAuction(adminToken, resubmitAuctionId, 'PRICE_NOT_SUITABLE');
    assert.strictEqual(rejected.status, 'CANCELLED');
    assert.strictEqual(rejected.rejectionCode, 'PRICE_NOT_SUITABLE');

    const hiddenAfterReject = await request('/api/auctions?status=all');
    assert(
      !hiddenAfterReject.data.data.auctions.some((item) => item.id === resubmitAuctionId),
      'Rejected auction leaked into the public feed'
    );
    pass('Rejected auction is hidden from the public feed');

    let resubmitState = null;
    for (let attempt = 1; attempt <= 3; attempt++) {
      const resubmit = await request(`/api/auctions/${resubmitAuctionId}/resubmit`, {
        method: 'POST',
        headers: auth(sellerToken),
        body: { proposedStartPrice: 300000 - attempt * 10000 },
      });
      assert.strictEqual(resubmit.status, 200, JSON.stringify(resubmit.data));
      resubmitState = resubmit.data.data.auction;
      assert.strictEqual(resubmitState.status, 'PENDING');
      assert.strictEqual(resubmitState.resubmitCount, attempt);
      await rejectAuction(adminToken, resubmitAuctionId, 'PRICE_NOT_SUITABLE');
    }

    const resubmitLimit = await request(`/api/auctions/${resubmitAuctionId}/resubmit`, {
      method: 'POST',
      headers: auth(sellerToken),
      body: { proposedStartPrice: 250000 },
    });
    assert.strictEqual(resubmitLimit.status, 409);
    assert.strictEqual(resubmitLimit.data.error.code, 'RESUBMIT_LIMIT_REACHED');
    pass('Seller can resubmit price-rejected auctions only three times');

    const notRareProductId = await createProduct(sellerToken, 'NotRare', 400000);
    const notRareAuction = await requestAuction(sellerToken, notRareProductId, 200000);
    const notRareRejected = await rejectAuction(adminToken, notRareAuction.id, 'NOT_RARE', false);
    assert.strictEqual(notRareRejected.status, 'CANCELLED');

    const notRareResubmit = await request(`/api/auctions/${notRareAuction.id}/resubmit`, {
      method: 'POST',
      headers: auth(sellerToken),
      body: { proposedStartPrice: 200000 },
    });
    assert.strictEqual(notRareResubmit.status, 409);
    assert.strictEqual(notRareResubmit.data.error.code, 'AUCTION_NOT_RARE');
    pass('NOT_RARE rejection blocks resubmission');

    const defaultProductId = await createProduct(sellerToken, 'Default', 350000);
    const defaultAuction = await requestAuction(sellerToken, defaultProductId, 150000);
    await approveAuction(adminToken, defaultAuction.id);

    const defaultBid = await request(`/api/auctions/${defaultAuction.id}/bids`, {
      method: 'POST',
      headers: auth(buyer3Token),
      body: { amountIdr: 150000 },
    });
    assert.strictEqual(defaultBid.status, 201, JSON.stringify(defaultBid.data));

    const defaultClose = await request(`/api/admin/auctions/${defaultAuction.id}/close`, {
      method: 'POST',
      headers: auth(adminToken),
    });
    assert.strictEqual(defaultClose.status, 200, JSON.stringify(defaultClose.data));
    assert.strictEqual(defaultClose.data.data.auction.status, 'PENDING_PAYMENT');

    await prisma.auction.update({
      where: { id: defaultAuction.id },
      data: { paymentDeadlineUtc: new Date(Date.now() - 60 * 1000) },
    });

    const sync = await request('/api/auctions?status=all');
    assert.strictEqual(sync.status, 200);

    const expired = await prisma.auction.findUnique({ where: { id: defaultAuction.id } });
    assert.strictEqual(expired.status, 'EXPIRED');
    assert.strictEqual(expired.heldAmountIdr.toNumber(), 0);
    assert(expired.paymentDefaultedAt);

    const blacklisted = await me(buyer3Token);
    assert.strictEqual(blacklisted.isAuctionBlacklisted, true);
    assert.strictEqual(blacklisted.walletBalance, 2000000);

    const defaultedProduct = await prisma.product.findUnique({ where: { id: defaultProductId } });
    assert.strictEqual(defaultedProduct.status, 'AVAILABLE');
    pass('Unpaid auction expires, refunds the hold, and blacklists the winner');

    const unblacklist = await request(`/api/admin/users/${buyer3.id}`, {
      method: 'PATCH',
      headers: auth(adminToken),
      body: { isAuctionBlacklisted: false },
    });
    assert.strictEqual(unblacklist.status, 200, JSON.stringify(unblacklist.data));

    const cleared = await me(buyer3Token);
    assert.strictEqual(cleared.isAuctionBlacklisted, false);
    pass('Admin can unblacklist an auction defaulter');

    const stats = await request('/api/admin/stats', { headers: auth(adminToken) });
    assert.strictEqual(stats.status, 200);
    assert(stats.data.data.settledAuctions >= 1);
    assert(stats.data.data.blacklistedUsers >= 0);
    pass('Admin dashboard stats expose auction counters');

    const forbidden = await request('/api/admin/stats', { headers: auth(buyer1Token) });
    assert.strictEqual(forbidden.status, 403);
    assert.strictEqual(forbidden.data.error.code, 'FORBIDDEN_ADMIN');
    pass('Non-admin user is blocked from admin endpoints');

    console.log(`\nAuction verification completed: ${passed} passed, ${failed} failed.`);
  } catch (error) {
    fail('Auction verification suite crashed', error);
    console.error(error);
  } finally {
    try {
      if (createdAuctionIds.length) {
        await prisma.order.deleteMany({
          where: {
            OR: [
              { auctionId: { in: createdAuctionIds } },
              { productId: { in: createdProductIds } },
            ],
          },
        });
        await prisma.walletTransaction.deleteMany({
          where: { auctionId: { in: createdAuctionIds } },
        });
      }

      if (createdProductIds.length) {
        await prisma.product.deleteMany({ where: { id: { in: createdProductIds } } });
      }

      if (createdUserIds.length) {
        await prisma.order.deleteMany({
          where: { OR: [{ buyerId: { in: createdUserIds } }, { sellerId: { in: createdUserIds } }] },
        });
        await prisma.walletTransaction.deleteMany({
          where: { userId: { in: createdUserIds } },
        });
        await prisma.user.deleteMany({ where: { id: { in: createdUserIds } } });
      }
    } catch (cleanupError) {
      console.error('Cleanup failed:', cleanupError);
      failed++;
    }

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
