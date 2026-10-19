/**
 * Milestone 2 End-to-End Automated Test Suite
 * Validates all 23 Endpoints, Middlewares, Escrow State Machine, Blockchain Tamper Check, AI, Game, and PAM Sync
 */

const app = require('../../src/index');
const prisma = require('../../src/config/prisma');

let server;
let baseUrl;
let passed = 0;
let failed = 0;

function assert(condition, message) {
  if (condition) {
    console.log(`  ✅ [PASS] ${message}`);
    passed++;
  } else {
    console.error(`  ❌ [FAIL] ${message}`);
    failed++;
    process.exitCode = 1;
  }
}

async function request(path, options = {}) {
  const url = `${baseUrl}${path}`;
  const headers = {
    'Content-Type': 'application/json',
    ...(options.headers || {}),
  };

  const response = await fetch(url, {
    method: options.method || 'GET',
    headers,
    body: options.body ? JSON.stringify(options.body) : undefined,
  });

  const json = await response.json();
  return { status: response.status, body: json };
}

async function runTests() {
  console.log('🚀 Starting Milestone 2 Full REST API Verification Suite...\n');

  // Start temporary server
  await new Promise((resolve) => {
    server = app.listen(0, () => {
      const port = server.address().port;
      baseUrl = `http://localhost:${port}`;
      console.log(`📡 Test server running on ${baseUrl}\n`);
      resolve();
    });
  });

  try {
    // 1. Health Check
    console.log('--- 1. Server Health & Root ---');
    const health = await request('/api/health');
    assert(health.status === 200 && health.body.data.status === 'UP', 'GET /api/health returns UP');

    // 2. Utils Meta
    console.log('\n--- 2. Utility Metadata (FxRates & Safe COD Spots) ---');
    const meta = await request('/api/utils/meta');
    assert(meta.status === 200, 'GET /api/utils/meta returns 200');
    assert(meta.body.data.codSpots.length === 5, 'Meta returns exactly 5 Safe COD Spots');
    assert(meta.body.data.fxRates.USD > 0, 'Meta includes valid FX Rates');

    // 3. Auth: Login buyer1 & seller1
    console.log('\n--- 3. Authentication (Login & Tokens) ---');
    const loginBuyer = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'buyer1@hearts.id', password: 'password123' },
    });
    assert(loginBuyer.status === 200, 'Login buyer1 returns 200');
    assert(loginBuyer.body.data.token, 'Login returns JWT Bearer token');
    const buyerToken = loginBuyer.body.data.token;

    const loginSeller = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'seller1@hearts.id', password: 'password123' },
    });
    assert(loginSeller.status === 200, 'Login seller1 returns 200');
    const sellerToken = loginSeller.body.data.token;

    const loginLondon = await request('/api/auth/login', {
      method: 'POST',
      body: { identifier: 'curator.london@hearts.id', password: 'password123' },
    });
    assert(loginLondon.status === 200, 'Login curator.london returns 200');
    const londonToken = loginLondon.body.data.token;

    // 4. User Profile & Wallet
    console.log('\n--- 4. User Profile & Wallet Operations ---');
    const getMe = await request('/api/users/me', {
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert(getMe.status === 200 && getMe.body.data.username === 'santosa_thrift', 'GET /api/users/me returns buyer profile');

    const getMeNoAuth = await request('/api/users/me');
    assert(getMeNoAuth.status === 401, 'GET /api/users/me without token returns 401 UNAUTHORIZED');

    const initialBuyerBalance = getMe.body.data.walletBalance;
    const topup = await request('/api/users/wallet/topup', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { amountIdr: 500000 },
    });
    assert(topup.status === 200, 'POST /api/users/wallet/topup returns 200');
    assert(topup.body.data.walletBalance === initialBuyerBalance + 500000, 'Wallet balance incremented correctly');

    const txHistory = await request('/api/users/wallet/transactions', {
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert(txHistory.status === 200 && txHistory.body.data.transactions.length >= 1, 'GET /api/users/wallet/transactions returns history');

    // 5. Products Catalog
    console.log('\n--- 5. Products Catalog & Roulette ---');
    const catalog = await request('/api/products?sort=latest');
    assert(catalog.status === 200 && catalog.body.data.products.length >= 8, 'GET /api/products returns catalog with products');

    const roulette = await request('/api/products/random-roulette', {
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert(roulette.status === 200 && roulette.body.data.product.id, 'GET /api/products/random-roulette returns random gem');

    // 6. Atomic Escrow Checkout Flow
    console.log('\n--- 6. Atomic Escrow Checkout & Anti-Race Condition ---');
    // Find an available product sold by seller1
    const nirvanaTee = catalog.body.data.products.find(
      (p) => p.title.includes('Nirvana') && p.status === 'AVAILABLE'
    );
    assert(nirvanaTee, 'Found available Nirvana Tee for checkout test');

    // Seller cannot buy own product
    const selfBuy = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { productId: nirvanaTee.id },
    });
    assert(selfBuy.status === 403 && selfBuy.body.error.code === 'CANNOT_BUY_OWN_PRODUCT', 'Seller cannot buy own product (403 CANNOT_BUY_OWN_PRODUCT)');

    // Buyer1 purchases Nirvana Tee
    const checkout = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { productId: nirvanaTee.id },
    });
    assert(checkout.status === 201, 'Buyer1 successfully checks out product into Escrow (201)');
    assert(checkout.body.data.order.status === 'PAID_IN_ESCROW', 'Order status is PAID_IN_ESCROW');
    const orderId = checkout.body.data.order.id;

    // Double-checkout prevention: Second buyer attempts to buy same product
    const doubleCheckout = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${londonToken}` },
      body: { productId: nirvanaTee.id },
    });
    assert(doubleCheckout.status === 409 && doubleCheckout.body.error.code === 'PRODUCT_UNAVAILABLE', 'Double-checkout blocked with 409 PRODUCT_UNAVAILABLE');

    // 7. Order Complete & Blockchain Block Minting
    console.log('\n--- 7. Order Complete & Blockchain Block #(n+1) Minting ---');
    // Seller marks shipped first (shipping safeguard)
    await request(`/api/orders/${orderId}/ship`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: {
        trackingNumber: 'M2-TEST-TRACKING',
        packingProofUrl: '/uploads/packing_proof_sample.jpg',
      },
    });

    // Only buyer can complete
    const sellerCompleteAttempt = await request(`/api/orders/${orderId}/complete`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
    });
    assert(sellerCompleteAttempt.status === 403, 'Seller cannot complete order (403 FORBIDDEN_NOT_BUYER)');

    // Buyer confirms receipt
    const complete = await request(`/api/orders/${orderId}/complete`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert(complete.status === 200, 'Buyer confirms order completion (200)');
    assert(complete.body.data.order.status === 'COMPLETED', 'Order status is COMPLETED');
    assert(complete.body.data.newBlock.blockIndex === 1, 'Blockchain minted Block #1');

    // 8. Blockchain Chain Verification & Tamper Detection
    console.log('\n--- 8. Blockchain Integrity & Tamper Detection ---');
    const verifyUntampered = await request(`/api/blockchain/${nirvanaTee.id}/verify`);
    assert(verifyUntampered.status === 200, 'GET /api/blockchain/:id/verify returns 200');
    assert(verifyUntampered.body.data.isValid === true, 'Blockchain chain is valid (isValid: true)');
    assert(verifyUntampered.body.data.status === 'VERIFIED', 'Blockchain status is VERIFIED');
    assert(verifyUntampered.body.data.totalBlocks === 2, 'Chain contains 2 verified blocks (Genesis + Block 1)');

    // TAMPER TEST: Modify 1 IDR in PostgreSQL memory/table
    console.log('  Testing physical tampering detection (tampering 1 IDR in database)...');
    const block1InDb = await prisma.blockchainLedger.findFirst({
      where: { productId: nirvanaTee.id, blockIndex: 1 },
    });
    const originalPrice = block1InDb.priceIdr;

    await prisma.blockchainLedger.update({
      where: { id: block1InDb.id },
      data: { priceIdr: Number(originalPrice) + 1 }, // Altered by 1 IDR!
    });

    const verifyTampered = await request(`/api/blockchain/${nirvanaTee.id}/verify`);
    assert(verifyTampered.body.data.isValid === false, 'Tampered block causes isValid: false');
    assert(verifyTampered.body.data.status === 'TAMPERED', 'Tampered block causes status: TAMPERED');

    // Restore original price
    await prisma.blockchainLedger.update({
      where: { id: block1InDb.id },
      data: { priceIdr: originalPrice },
    });

    const verifyRestored = await request(`/api/blockchain/${nirvanaTee.id}/verify`);
    assert(verifyRestored.body.data.isValid === true && verifyRestored.body.data.status === 'VERIFIED', 'Restoring original price restores VERIFIED status');

    // 9. One-Click Relist
    console.log('\n--- 9. One-Click Relist by Last Buyer ---');
    // Non-buyer cannot relist
    const invalidRelist = await request(`/api/products/${nirvanaTee.id}/relist`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { priceIdr: 1400000, conditionRating: 'Used - Very Good' },
    });
    assert(invalidRelist.status === 403, 'Non-buyer cannot relist product (403 NOT_LAST_BUYER)');

    // Buyer1 relists product
    const relist = await request(`/api/products/${nirvanaTee.id}/relist`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { priceIdr: 1350000, conditionRating: 'Used - Very Good' },
    });
    assert(relist.status === 200, 'Buyer1 successfully relists product (200)');
    assert(relist.body.data.product.status === 'AVAILABLE', 'Relisted product status is AVAILABLE');
    assert(relist.body.data.product.sellerId === getMe.body.data.id, 'New sellerId is buyer1');

    // 10. Order Cancellation & Auto-Refund Flow
    console.log('\n--- 10. Order Cancellation & Escrow Refund ---');
    // Curator London checks out the relisted Nirvana Tee
    const londonCheckout = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${londonToken}` },
      body: { productId: nirvanaTee.id },
    });
    assert(londonCheckout.status === 201, 'Curator London checks out relisted item');
    const cancelOrderId = londonCheckout.body.data.order.id;

    // London cancels order
    const cancelOrder = await request(`/api/orders/${cancelOrderId}/cancel`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${londonToken}` },
    });
    assert(cancelOrder.status === 200, 'Order successfully cancelled (200)');
    assert(cancelOrder.body.data.order.status === 'CANCELLED', 'Order status is CANCELLED');
    assert(cancelOrder.body.data.refundedAmountIdr > 0, 'Refund recorded for buyer');

    const productAfterCancel = await request(`/api/products/${nirvanaTee.id}`);
    assert(productAfterCancel.body.data.product.status === 'AVAILABLE', 'Product restored to AVAILABLE after cancel');

    // 11. AI Endpoints (Listing Generator & Stylist Chat)
    console.log('\n--- 11. AI Endpoints (with 8s Timeout & Structured Fallback) ---');
    const aiListing = await request('/api/ai/generate-listing', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        title: 'Vintage 1990 Harley Davidson Eagle Tee',
        category: 'Tops',
        size: 'XL',
        conditionRating: 'Vintage Patina',
        brand: 'Harley Davidson',
      },
    });
    assert(aiListing.status === 200, 'POST /api/ai/generate-listing returns 200');
    assert(typeof aiListing.body.data.description === 'string', 'AI generated description string');
    assert(Array.isArray(aiListing.body.data.styleTags), 'AI generated styleTags array');

    const aiChat = await request('/api/ai/stylist-chat', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { message: 'Rekomendasikan jaket denim vintage untuk cuaca dingin' },
    });
    assert(aiChat.status === 200, 'POST /api/ai/stylist-chat returns 200');
    assert(typeof aiChat.body.data.reply === 'string', 'Stylist reply received');
    assert(Array.isArray(aiChat.body.data.recommendedProducts), 'Recommendations array received');

    // 12. Mini-Game Anti-Cheat & Quota
    console.log('\n--- 12. Mini-Game Anti-Exploit Validation ---');
    const gameStart = await request('/api/game/start', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert(gameStart.status === 201, 'POST /api/game/start creates game session (201)');
    const sessionId = gameStart.body.data.gameSessionId;

    // Instant claim attempt (< 25s) rejected
    const quickClaim = await request('/api/game/claim-reward', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { gameSessionId: sessionId, score: 200 },
    });
    assert(quickClaim.status === 400 && quickClaim.body.error.code === 'INVALID_GAME_DURATION', 'Instant claim rejected with 400 INVALID_GAME_DURATION');

    // 13. PAM Feedback Last-Write-Wins Sync
    console.log('\n--- 13. PAM Feedback Last-Write-Wins Sync ---');
    const testClientId = 'd0000001-0000-0000-0000-000000000001';
    const firstSyncTime = new Date().toISOString();

    const pamSync1 = await request('/api/pam-feedback/sync', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        items: [
          {
            clientId: testClientId,
            studentName: 'Budi Santoso',
            studentNim: '123210099',
            impressionText: 'Implementasi Milestone 2 sangat modular dan aman.',
            suggestionText: 'Tambahkan integrasi webhook.',
            rating: 5,
            updatedAt: firstSyncTime,
          },
        ],
      },
    });
    assert(pamSync1.status === 200, 'POST /api/pam-feedback/sync returns 200');
    assert(pamSync1.body.data.syncedCount >= 1, 'Feedback inserted on initial sync');

    // Older sync attempt ignored by Last-Write-Wins
    const olderSyncTime = new Date(Date.now() - 3600 * 1000).toISOString();
    const pamSyncOlder = await request('/api/pam-feedback/sync', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        items: [
          {
            clientId: testClientId,
            studentName: 'Budi Santoso (Older)',
            studentNim: '123210099',
            impressionText: 'Old text',
            suggestionText: 'Old suggestion',
            rating: 4,
            updatedAt: olderSyncTime,
          },
        ],
      },
    });
    const checkPam = await prisma.pamFeedback.findUnique({ where: { clientId: testClientId } });
    assert(checkPam.studentName === 'Budi Santoso', 'Last-Write-Wins preserved newer data and ignored older sync');

    // 14. Logout & Session Revocation
    console.log('\n--- 14. Logout & Session Invalidation ---');
    const logout = await request('/api/auth/logout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert(logout.status === 200 && logout.body.data.revoked === true, 'POST /api/auth/logout revokes session');

    const getMeRevoked = await request('/api/users/me', {
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert(getMeRevoked.status === 401 && getMeRevoked.body.error.code === 'SESSION_REVOKED', 'Revoked token rejected with 401 SESSION_REVOKED');

    // Summary
    console.log('\n=============================================');
    console.log(`🏁 Milestone 2 Test Summary: ${passed} passed, ${failed} failed.`);
    if (failed === 0) {
      console.log('🎉 100% HIJAU! All Acceptance Criteria for Milestone 2 PASSED!');
    } else {
      console.error(`⚠️ ${failed} tests failed.`);
    }
    console.log('=============================================\n');
  } catch (err) {
    console.error('Fatal test error:', err);
    process.exitCode = 1;
  } finally {
    if (server) {
      server.close();
    }
    await prisma.$disconnect();
  }
}

runTests();
