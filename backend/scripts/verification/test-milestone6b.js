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
  console.log('🚀 Starting Milestone 6B (Logistics, Addresses, Escrow & Payment) Verification Suite...\n');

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
    // 0. Login buyer1 and seller1
    const loginBuyer = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'buyer1@hearts.id', password: 'password123' },
    });
    assert.strictEqual(loginBuyer.status, 200);
    const buyerToken = loginBuyer.data.data.token;
    const buyerId = loginBuyer.data.data.user.id;

    const loginSeller = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'seller1@hearts.id', password: 'password123' },
    });
    assert.strictEqual(loginSeller.status, 200);
    const sellerToken = loginSeller.data.data.token;
    const sellerId = loginSeller.data.data.user.id;
    pass('Auth login buyer1 & seller1 successful');

    // 1. FR-48: Address Book API
    console.log('\n--- 1. FR-48: Address Book API & Emsifa Integration ---');
    const newAddressRes = await request('/api/users/addresses', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        recipientName: 'Santosa Preloved',
        phone: '+6281234567890',
        provinceId: '31',
        provinceName: 'DKI JAKARTA',
        regencyId: '3174',
        regencyName: 'KOTA ADM. JAKARTA SELATAN',
        districtId: '317406',
        districtName: 'KEBAYORAN BARU',
        streetAddress: 'Jl. Melawai IV No. 28, Blok M',
        postalCode: '12160',
        isPrimary: true,
      },
    });

    assert.strictEqual(newAddressRes.status, 201);
    assert(newAddressRes.data.data.address.id);
    const addressId = newAddressRes.data.data.address.id;
    pass('Address created with province, regency, district, street & postal code');

    const listAddressRes = await request('/api/users/addresses', {
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert.strictEqual(listAddressRes.status, 200);
    assert(listAddressRes.data.data.addresses.length >= 1);
    pass('List user addresses successfully retrieved');

    // 2. FR-49: Checkout with Courier and Shipping Cost
    console.log('\n--- 2. FR-49: Multi-Courier Checkout & Dynamic Shipping Cost ---');
    // Ensure buyer has sufficient balance
    await prisma.user.update({
      where: { id: buyerId },
      data: { walletBalance: 5000000.0 },
    });

    // Create a test product
    const testProduct = await prisma.product.create({
      data: {
        sellerId,
        title: 'Archive 90s Bomber Jacket Test M6B',
        description: 'Test product for milestone 6b multi-courier and shipping lifecycle.',
        category: 'Outerwear',
        size: 'L',
        conditionRating: '9/10 Mint',
        priceIdr: 450000.0,
        imageUrl: '/uploads/sample.jpg',
        styleTags: ['Archive', 'Vintage', '90s'],
        status: 'AVAILABLE',
      },
    });

    const courierShippingCost = 18000.0;
    const checkoutRes = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        productId: testProduct.id,
        shippingAddressId: addressId,
        courierName: 'JNE Reguler (2-3 Hari)',
        shippingCostIdr: courierShippingCost,
      },
    });

    assert.strictEqual(checkoutRes.status, 201);
    const orderData = checkoutRes.data.data.order;
    assert.strictEqual(orderData.status, 'PAID_IN_ESCROW');
    assert.strictEqual(Number(orderData.shippingCostIdr), courierShippingCost);
    assert.strictEqual(Number(orderData.netPaidIdr), 450000.0 + courierShippingCost);
    pass('Checkout with JNE courier & shipping cost calculated into Escrow netPaidIdr');

    // 3. FR-50: Complete Escrow Lifecycle
    console.log('\n--- 3. FR-50: Complete Escrow Lifecycle (PAID_IN_ESCROW -> SHIPPED -> COMPLETED) ---');
    // Try to complete before shipped (MUST FAIL with 409)
    const earlyCompleteRes = await request(`/api/orders/${orderData.id}/complete`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert.strictEqual(earlyCompleteRes.status, 409);
    pass('Buyer cannot complete order while still PAID_IN_ESCROW (Strict Protection)');

    // Seller enters tracking number (ship)
    const shipRes = await request(`/api/orders/${orderData.id}/ship`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: {
        trackingNumber: 'JNE-8829104921X',
        packingProofUrl: '/uploads/packing_proof_sample.jpg',
      },
    });
    assert.strictEqual(shipRes.status, 200);
    assert.strictEqual(shipRes.data.data.order.status, 'SHIPPED');
    assert.strictEqual(shipRes.data.data.order.trackingNumber, 'JNE-8829104921X');
    pass('Seller successfully input tracking number, transitioned to SHIPPED');

    // Seller balance before completion
    const sellerBefore = await prisma.user.findUnique({ where: { id: sellerId } });

    // Buyer confirms receipt (complete)
    const completeRes = await request(`/api/orders/${orderData.id}/complete`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert.strictEqual(completeRes.status, 200);
    assert.strictEqual(completeRes.data.data.order.status, 'COMPLETED');
    assert(completeRes.data.data.newBlock.currentHash);

    // Verify seller received product price + shipping cost
    const sellerAfter = await prisma.user.findUnique({ where: { id: sellerId } });
    const expectedAddition = 450000.0 + courierShippingCost;
    assert.strictEqual(
      Number(sellerAfter.walletBalance),
      Number(sellerBefore.walletBalance) + expectedAddition
    );
    pass('Buyer completed order after SHIPPED; seller received escrow release with shipping fee & block minted');

    // 4. FR-51: Top-Up Simulator Verification
    console.log('\n--- 4. FR-51: Payment Gateway Top-Up Simulator ---');
    const topupAmount = 250000.0;
    const buyerBalanceBefore = (await prisma.user.findUnique({ where: { id: buyerId } })).walletBalance;
    const topupRes = await request('/api/users/wallet/topup', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { amountIdr: topupAmount },
    });
    assert.strictEqual(topupRes.status, 200);
    const buyerBalanceAfter = (await prisma.user.findUnique({ where: { id: buyerId } })).walletBalance;
    assert.strictEqual(Number(buyerBalanceAfter), Number(buyerBalanceBefore) + topupAmount);
    pass('Top-Up simulated successfully via wallet API');

  } catch (err) {
    fail('Milestone 6B test execution failed', err);
  } finally {
    if (server) {
      server.close();
    }
    await prisma.$disconnect();
    console.log(`\n========================================`);
    console.log(`Tests Passed: ${testsPassed}`);
    console.log(`Tests Failed: ${testsFailed}`);
    console.log(`========================================\n`);
    process.exit(testsFailed > 0 ? 1 : 0);
  }
}

run();
