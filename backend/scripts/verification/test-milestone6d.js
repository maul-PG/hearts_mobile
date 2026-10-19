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

  if (body && typeof body === 'object' && !(body instanceof Buffer)) {
    headers['Content-Type'] = 'application/json';
    body = JSON.stringify(body);
  }

  const response = await fetch(url, {
    method,
    headers,
    body,
  });

  const status = response.status;
  let data;
  try {
    data = await response.json();
  } catch {
    data = null;
  }

  return { status, data };
}

async function run() {
  console.log('🚀 Starting Milestone 6D (Disputes, Reviews, Bundles, Vacation Mode & Price Drop) Verification Suite...\n');

  await new Promise((resolve) => {
    server = http.createServer(app);
    server.listen(0, () => {
      const port = server.address().port;
      baseUrl = `http://localhost:${port}`;
      console.log(`📡 Test server running on ${baseUrl}\n`);
      resolve();
    });
  });

  let testsPassed = 0;
  let testsFailed = 0;

  function pass(msg) {
    testsPassed++;
    console.log(`  ✅ [PASS] ${msg}`);
  }

  function fail(msg, err) {
    testsFailed++;
    console.error(`  ❌ [FAIL] ${msg}`, err);
  }

  try {
    // 0. Login buyer and seller
    const loginBuyer = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'buyer1@hearts.id', password: 'password123' },
    });
    assert.strictEqual(loginBuyer.status, 200);
    const buyerToken = loginBuyer.data.data.token;
    const buyerUser = loginBuyer.data.data.user;

    const loginSeller = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'seller1@hearts.id', password: 'password123' },
    });
    assert.strictEqual(loginSeller.status, 200);
    const sellerToken = loginSeller.data.data.token;
    const sellerUser = loginSeller.data.data.user;

    // Reset seller vacation mode to false initially
    await prisma.user.update({
      where: { id: sellerUser.id },
      data: { isVacationMode: false },
    });

    pass('Auth login for buyer1 and seller1 verified');

    // 1. Create a test product
    const product1 = await prisma.product.create({
      data: {
        sellerId: sellerUser.id,
        title: `Vintage Burberry Trench ${Date.now()}`,
        description: 'Iconic archive piece',
        category: 'Outerwear',
        size: 'L',
        conditionRating: '9/10 Like New',
        priceIdr: 500000,
        imageUrl: '/uploads/sample.jpg',
        styleTags: ['burberry', 'archive'],
        status: 'AVAILABLE',
      },
    });

    // TEST FR-56: Price Drop Detection
    const priceDropRes = await request(`/api/products/${product1.id}`, {
      method: 'PUT',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { priceIdr: 450000 },
    });
    assert.strictEqual(priceDropRes.status, 200);
    assert.strictEqual(priceDropRes.data.data.priceDropped, true);
    assert.strictEqual(priceDropRes.data.data.newPrice, 450000);
    assert.strictEqual(priceDropRes.data.data.oldPrice, 500000);
    pass('FR-56: Price Drop Alert verified on product price update (500k -> 450k)');

    // TEST FR-60: Seller Vacation Mode Blocks Checkout
    const toggleVacation = await request('/api/users/profile', {
      method: 'PUT',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { isVacationMode: true, vacationMessage: 'Sedang liburan akhir pekan' },
    });
    assert.strictEqual(toggleVacation.status, 200);
    assert.strictEqual(toggleVacation.data.data.user.isVacationMode, true);

    const vacationCheckout = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { productId: product1.id },
    });
    assert.strictEqual(vacationCheckout.status, 400);
    assert.strictEqual(vacationCheckout.data.error.code, 'SELLER_ON_VACATION');
    pass('FR-60: Seller Vacation Mode correctly blocks checkout with SELLER_ON_VACATION');

    // Turn off vacation mode to continue order lifecycle
    await request('/api/users/profile', {
      method: 'PUT',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { isVacationMode: false },
    });

    // Ensure buyer has enough balance
    await prisma.user.update({
      where: { id: buyerUser.id },
      data: { walletBalance: 5000000 },
    });

    // Normal Checkout
    const checkoutRes = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { productId: product1.id, shippingCostIdr: 20000 },
    });
    assert.strictEqual(checkoutRes.status, 201);
    const order1Id = checkoutRes.data.data.order.id;
    pass('Buyer checked out order successfully (PAID_IN_ESCROW)');

    // TEST FR-59: Packing Proof Safeguard (Must upload photo before inputting resi)
    const shipWithoutProof = await request(`/api/orders/${order1Id}/ship`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { trackingNumber: 'JNE-123456789' },
    });
    assert.strictEqual(shipWithoutProof.status, 400);
    assert.strictEqual(shipWithoutProof.data.error.code, 'PACKING_PROOF_REQUIRED');
    pass('FR-59: Ship rejected when packing proof is missing (PACKING_PROOF_REQUIRED)');

    const shipWithProof = await request(`/api/orders/${order1Id}/ship`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: {
        trackingNumber: 'JNE-987654321',
        packingProofUrl: '/uploads/packing_proof_test.jpg',
      },
    });
    assert.strictEqual(shipWithProof.status, 200);
    assert.strictEqual(shipWithProof.data.data.order.status, 'SHIPPED');
    assert.strictEqual(shipWithProof.data.data.order.packingProofUrl, '/uploads/packing_proof_test.jpg');
    pass('FR-59: Seller ships order with tracking number + packing proof photo successfully');

    // TEST FR-52: Dispute & Komplain Center (Buyer files complaint while SHIPPED)
    const disputeRes = await request(`/api/orders/${order1Id}/dispute`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { reason: 'Kancing jaket lepas dan ada sobekan tersembunyi' },
    });
    assert.strictEqual(disputeRes.status, 200);
    assert.strictEqual(disputeRes.data.data.order.status, 'DISPUTED');
    pass('FR-52: Complaint filed by buyer, order status changed to DISPUTED');

    // Verify completing is blocked when DISPUTED
    const completeBlocked = await request(`/api/orders/${order1Id}/complete`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert.strictEqual(completeBlocked.status, 409);
    assert.strictEqual(completeBlocked.data.error.code, 'ORDER_IN_DISPUTE');
    pass('FR-52: Escrow completion blocked during dispute (ORDER_IN_DISPUTE)');

    // Resolve dispute with RELEASE_SELLER to test review
    const resolveRes = await request(`/api/orders/${order1Id}/resolve-dispute`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { resolution: 'RELEASE_SELLER' },
    });
    assert.strictEqual(resolveRes.status, 200);
    assert.strictEqual(resolveRes.data.data.order.status, 'COMPLETED');
    pass('FR-52: Dispute resolved successfully, status is now COMPLETED');

    // TEST FR-53: Two-Way C2C Review System
    const reviewRes = await request(`/api/orders/${order1Id}/review`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        rating: 5,
        comment: 'Barang vintage sangat langka dan original, respon penjual sangat cepat!',
      },
    });
    assert.strictEqual(reviewRes.status, 201);
    assert.strictEqual(reviewRes.data.data.review.rating, 5);
    pass('FR-53: Buyer submitted 5-star review + comment successfully');

    // Duplicate review should be blocked
    const duplicateReview = await request(`/api/orders/${order1Id}/review`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { rating: 4, comment: 'Coba review lagi' },
    });
    assert.strictEqual(duplicateReview.status, 409);
    pass('FR-53: Duplicate review on same order rejected (ALREADY_REVIEWED)');

    // Check Seller Reviews & Aggregate Rating
    const sellerReviews = await request(`/api/users/${sellerUser.id}/reviews`);
    assert.strictEqual(sellerReviews.status, 200);
    assert(sellerReviews.data.data.totalReviews >= 1);
    assert.strictEqual(typeof sellerReviews.data.data.averageRating, 'number');
    pass(`FR-53: Seller aggregate rating verified: ⭐ ${sellerReviews.data.data.averageRating} (${sellerReviews.data.data.totalReviews} ulasan)`);

    // TEST FR-58: Bundle & Save Multi-Item Checkout
    // Create 2 products by the same seller
    const bundleP1 = await prisma.product.create({
      data: {
        sellerId: sellerUser.id,
        title: `Raf Simons Sweater ${Date.now()}`,
        description: 'Archive piece 1',
        category: 'Tops',
        size: 'M',
        conditionRating: '8/10 Good',
        priceIdr: 300000,
        imageUrl: '/uploads/sample1.jpg',
        styleTags: ['raf'],
        status: 'AVAILABLE',
      },
    });

    const bundleP2 = await prisma.product.create({
      data: {
        sellerId: sellerUser.id,
        title: `Undercover Cargo Pants ${Date.now()}`,
        description: 'Archive piece 2',
        category: 'Pants',
        size: '32',
        conditionRating: '9/10 Like New',
        priceIdr: 400000,
        imageUrl: '/uploads/sample2.jpg',
        styleTags: ['undercover'],
        status: 'AVAILABLE',
      },
    });

    // Total original = 300.000 + 400.000 = 700.000
    // 10% Bundle Discount = 70.000
    // Single shipping = 25.000
    // Net Paid = 700.000 - 70.000 + 25.000 = 655.000
    const bundleRes = await request('/api/orders/bundle-checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        productIds: [bundleP1.id, bundleP2.id],
        shippingCostIdr: 25000,
        courierName: 'J&T Express (Bundle)',
      },
    });

    assert.strictEqual(bundleRes.status, 201);
    assert.strictEqual(bundleRes.data.data.totalOriginalPrice, 700000);
    assert.strictEqual(bundleRes.data.data.bundleDiscountIdr, 70000);
    assert.strictEqual(bundleRes.data.data.shippingCostIdr, 25000);
    assert.strictEqual(bundleRes.data.data.netPaidIdr, 655000);
    assert.strictEqual(bundleRes.data.data.orders.length, 2);
    pass('FR-58: Bundle & Save verified: 2 items combined with 10% discount (Rp 70.000) and single shipping fee (Rp 25.000)');

  } catch (err) {
    fail('Test suite encountered an error', err);
  } finally {
    if (server) {
      server.close();
    }
    await prisma.$disconnect();
    console.log('\n=======================================');
    if (testsFailed === 0) {
      console.log(`🎉 All ${testsPassed} Milestone 6D backend tests passed!`);
    } else {
      console.log(`⚠️ Completed with ${testsPassed} passed and ${testsFailed} failed.`);
    }
    console.log('=======================================\n');
    process.exit(testsFailed === 0 ? 0 : 1);
  }
}

run();
