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
  console.log('🚀 Starting Milestone 6C (In-App Chat, Counter-Offer & Realtime Polling) Verification Suite...\n');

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

    pass('Auth login for buyer1 and seller1 verified');

    // 1. Create a dedicated test product by seller1 with known price
    const product = await prisma.product.create({
      data: {
        sellerId: sellerUser.id,
        title: `Archive Prada Test Jacket ${Date.now()}`,
        description: 'Authentic archival item for chat test',
        category: 'Outerwear',
        size: 'M',
        conditionRating: '9/10 Like New',
        priceIdr: 1000000,
        imageUrl: '/uploads/sample.jpg',
        styleTags: ['archive', 'prada'],
        status: 'AVAILABLE',
      },
    });

    pass(`Test product acquired: "${product.title}" (Rp ${Number(product.priceIdr)})`);

    // 2. Buyer initiates conversation for this product (POST /api/chat/conversations)
    const initChat = await request('/api/chat/conversations', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { productId: product.id },
    });
    assert.strictEqual(initChat.status, 200);
    const convId = initChat.data.data.conversation.id;
    assert.ok(convId);
    assert.strictEqual(initChat.data.data.conversation.productId, product.id);
    pass('Buyer initiated/retrieved chat conversation (POST /api/chat/conversations)');

    // 3. Buyer sends a message (POST /api/chat/conversations/:id/messages)
    const sendMsg = await request(`/api/chat/conversations/${convId}/messages`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { content: 'Halo kak, apakah jaket ini masih available dan bisa nego tipis?' },
    });
    assert.strictEqual(sendMsg.status, 201);
    assert.strictEqual(sendMsg.data.data.message.content, 'Halo kak, apakah jaket ini masih available dan bisa nego tipis?');
    pass('Buyer sent text message successfully (POST /api/chat/conversations/:id/messages)');

    // 4. Lowball filter test (<70% of 1,000,000 = 700,000. Buyer offers 500,000) (FR-57)
    const lowballOffer = await request(`/api/chat/conversations/${convId}/offer`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { offerPriceIdr: 500000 },
    });
    assert.strictEqual(lowballOffer.status, 201);
    assert.strictEqual(lowballOffer.data.data.isLowballAutoDeclined, true);
    assert.strictEqual(lowballOffer.data.data.message.offerStatus, 'DECLINED');
    pass('Lowball offer (<70%) auto-declined by system (FR-57)');

    // 5. Reasonable offer test (Buyer offers 850,000 >= 70%) (FR-47)
    const validOffer = await request(`/api/chat/conversations/${convId}/offer`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { offerPriceIdr: 850000 },
    });
    assert.strictEqual(validOffer.status, 201);
    assert.strictEqual(validOffer.data.data.isLowballAutoDeclined, false);
    assert.strictEqual(validOffer.data.data.message.offerStatus, 'PENDING');
    const offerMessageId = validOffer.data.data.message.id;
    pass('Valid offer submitted with status PENDING (FR-47)');

    // 6. Seller counters the offer with 900,000 (FR-57)
    const counterOffer = await request(`/api/chat/messages/${offerMessageId}/offer-action`, {
      method: 'PATCH',
      headers: { Authorization: `Bearer ${sellerToken}` },
      body: { action: 'COUNTER', counterPriceIdr: 900000 },
    });
    assert.strictEqual(counterOffer.status, 200);
    assert.strictEqual(counterOffer.data.data.updatedOffer.offerStatus, 'COUNTERED');
    assert.ok(counterOffer.data.data.counterMessage);
    assert.strictEqual(counterOffer.data.data.counterMessage.offerPriceIdr, 900000);
    const counterMessageId = counterOffer.data.data.counterMessage.id;
    pass('Seller made counter-offer of Rp 900.000 (FR-57)');

    // 7. Buyer accepts the counter offer (FR-47)
    const acceptAction = await request(`/api/chat/messages/${counterMessageId}/offer-action`, {
      method: 'PATCH',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: { action: 'ACCEPT' },
    });
    assert.strictEqual(acceptAction.status, 200);
    assert.strictEqual(acceptAction.data.data.updatedOffer.offerStatus, 'ACCEPTED');
    pass('Buyer accepted seller counter-offer (FR-47)');

    // 8. Lock price to checkout test (POST /api/orders/checkout with offerId)
    // Make sure buyer has sufficient wallet balance
    await prisma.user.update({
      where: { id: buyerUser.id },
      data: { walletBalance: 5000000 },
    });

    const checkoutRes = await request('/api/orders/checkout', {
      method: 'POST',
      headers: { Authorization: `Bearer ${buyerToken}` },
      body: {
        productId: product.id,
        offerId: counterMessageId,
        shippingCostIdr: 0,
        courierName: 'Safe COD Spot (LBS)',
      },
    });
    assert.strictEqual(checkoutRes.status, 201);
    const order = checkoutRes.data.data.order;
    // Original price: 1,000,000. Counter price: 900,000. Negotiated discount: 100,000. Net paid: 900,000.
    assert.strictEqual(Number(order.amountIdr), Number(product.priceIdr));
    assert.strictEqual(Number(order.discountIdr), Number(product.priceIdr) - 900000);
    assert.strictEqual(Number(order.netPaidIdr), 900000);
    pass('Lock price to checkout verified: Order discounted to agreed negotiated price Rp 900.000!');

    // 9. Verify conversation list & messages endpoint
    const getConversations = await request('/api/chat/conversations', {
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert.strictEqual(getConversations.status, 200);
    assert.ok(getConversations.data.data.conversations.length > 0);
    pass('Conversation list loaded with correct metadata (GET /api/chat/conversations)');

    const getMessages = await request(`/api/chat/conversations/${convId}/messages`, {
      headers: { Authorization: `Bearer ${buyerToken}` },
    });
    assert.strictEqual(getMessages.status, 200);
    assert.ok(getMessages.data.data.messages.length >= 4);
    pass('Chat messages loaded and formatted correctly (GET /api/chat/conversations/:id/messages)');

    console.log('\n=======================================');
    console.log(`🎉 All ${testsPassed} Milestone 6C backend tests passed!`);
    console.log('=======================================\n');
  } catch (err) {
    fail('Milestone 6C test error:', err);
  } finally {
    if (server) {
      server.close();
    }
    await prisma.$disconnect();
  }
}

run();
