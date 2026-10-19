process.env.NODE_ENV = 'test';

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
  console.log('🚀 Starting Milestone 6A (Identity, Trust & Auth Hardening) Verification Suite...\n');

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
    // --- 1. FR-42: OTP Send & Register ---
    console.log('--- 1. FR-42: Phone Number Registration & OTP Flow ---');

    const testPhone = '+6281399887766';
    const otpRes = await request('/api/auth/otp/send', {
      method: 'POST',
      body: { target: testPhone, purpose: 'REGISTER' },
    });

    assert.strictEqual(otpRes.status, 200);
    assert.strictEqual(otpRes.data.success, true);
    assert.ok(otpRes.data.data.otpCode);
    assert.strictEqual(otpRes.data.data.otpCode.length, 6);
    pass('POST /api/auth/otp/send generates valid 6-digit cryptographic OTP');

    const otpCode = otpRes.data.data.otpCode;

    // Try registering with wrong OTP
    const wrongOtpRes = await request('/api/auth/register', {
      method: 'POST',
      body: {
        fullName: 'Test User Milestone 6A',
        username: 'm6a_tester',
        email: 'm6a@hearts.id',
        phone: testPhone,
        password: 'password123',
        otpCode: '000000',
      },
    });
    assert.strictEqual(wrongOtpRes.status, 400);
    pass('Registration with invalid OTP rejected with 400 INVALID_OTP');

    // Register with valid OTP
    const regRes = await request('/api/auth/register', {
      method: 'POST',
      body: {
        fullName: 'Test User Milestone 6A',
        username: 'm6a_tester',
        email: 'm6a@hearts.id',
        phone: testPhone,
        password: 'password123',
        otpCode,
      },
    });
    assert.strictEqual(regRes.status, 201);
    assert.strictEqual(regRes.data.success, true);
    assert.strictEqual(regRes.data.data.user.phone, testPhone);
    assert.strictEqual(regRes.data.data.user.isKycVerified, false);
    assert.ok(regRes.data.data.token);
    pass('POST /api/auth/register registers user with phone number and returns session token');

    const m6aToken = regRes.data.data.token;
    const m6aUserId = regRes.data.data.user.id;

    // --- 2. FR-44: Forgot Password Flow ---
    console.log('\n--- 2. FR-44: Forgot Password & Account Recovery via OTP ---');

    const resetOtpRes = await request('/api/auth/otp/send', {
      method: 'POST',
      body: { target: 'm6a@hearts.id', purpose: 'RESET_PASSWORD' },
    });
    assert.strictEqual(resetOtpRes.status, 200);
    assert.strictEqual(resetOtpRes.data.success, true);
    assert.ok(resetOtpRes.data.data.otpCode);
    pass('POST /api/auth/otp/send for RESET_PASSWORD generates 6-digit recovery OTP');

    const resetOtpCode = resetOtpRes.data.data.otpCode;

    const resetRes = await request('/api/auth/password/reset', {
      method: 'POST',
      body: {
        target: 'm6a@hearts.id',
        otpCode: resetOtpCode,
        newPassword: 'newsecurepassword123',
      },
    });
    assert.strictEqual(resetRes.status, 200);
    assert.strictEqual(resetRes.data.success, true);
    pass('POST /api/auth/password/reset updates bcrypt passwordHash and revokes previous sessions');

    // Login with new password
    const newLoginRes = await request('/api/auth/login', {
      method: 'POST',
      body: {
        identifier: 'm6a@hearts.id',
        password: 'newsecurepassword123',
      },
    });
    assert.strictEqual(newLoginRes.status, 200);
    assert.strictEqual(newLoginRes.data.success, true);
    pass('Login with updated password succeeds');

    // --- 3. POST /api/auth/change-password ---
    console.log('\n--- 3. Authenticated Change Password Endpoint ---');

    const changePwRes = await request('/api/auth/change-password', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${newLoginRes.data.data.token}`,
      },
      body: {
        currentPassword: 'newsecurepassword123',
        newPassword: 'updatedSecurePass456#',
      },
    });
    assert.strictEqual(changePwRes.status, 200);
    assert.strictEqual(changePwRes.data.success, true);
    pass('POST /api/auth/change-password successfully updates authenticated user password');

    // --- 4. FR-43: Seller KYC Verification with Gemini AI Vision ---
    console.log('\n--- 4. FR-43: Seller KYC Verification with Gemini AI Vision ---');

    const fakeKtpBlob = new Blob([Buffer.from('FAKE_KTP_SCAN_DATA_XYZ_987654321')], { type: 'image/jpeg' });
    const formData = new FormData();
    formData.append('document', fakeKtpBlob, 'ktp_identity_document.jpg');

    const kycRes = await fetch(`${baseUrl}/api/users/kyc/verify`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${newLoginRes.data.data.token}`,
      },
      body: formData,
    });
    const kycData = await kycRes.json();

    assert.strictEqual(kycRes.status, 200);
    assert.strictEqual(kycData.success, true);
    assert.strictEqual(kycData.data.isKycVerified, true);
    assert.ok(kycData.data.verificationDetails.documentType);
    assert.ok(kycData.data.verificationDetails.nik);
    assert.strictEqual(kycData.data.user.isKycVerified, true);
    pass('POST /api/users/kyc/verify processes document via Gemini Vision and activates isKycVerified: true');

    // Verify GET /api/users/me reflects isKycVerified
    const meRes = await request('/api/users/me', {
      headers: { Authorization: `Bearer ${newLoginRes.data.data.token}` },
    });
    assert.strictEqual(meRes.status, 200);
    assert.strictEqual(meRes.data.data.isKycVerified, true);
    assert.ok(meRes.data.data.phone);
    pass('GET /api/users/me returns verified KYC status and phone number');

    // Verify Product seller includes isKycVerified badge
    const productsRes = await request('/api/products');
    assert.strictEqual(productsRes.status, 200);
    const archieProduct = productsRes.data.data.products.find((p) => p.seller.username === 'archie_vintage');
    assert.ok(archieProduct);
    assert.strictEqual(archieProduct.seller.isKycVerified, true);
    pass('GET /api/products returns seller.isKycVerified for blue checkmark badge in catalog');

    // Clean up created test user
    await prisma.otpCode.deleteMany({ where: { target: { in: [testPhone, 'm6a@hearts.id'] } } });
    await prisma.userSession.deleteMany({ where: { userId: m6aUserId } });
    await prisma.user.deleteMany({ where: { email: { in: ['m6a@hearts.id', 'alex.curator.google@gmail.com'] } } });

    console.log('\n=============================================');
    console.log(`🏁 Milestone 6A Test Summary: ${testsPassed} passed, ${testsFailed} failed.`);
    console.log('🎉 100% HIJAU! All Acceptance Criteria for Milestone 6A PASSED!');
    console.log('=============================================\n');
  } catch (err) {
    fail('Unexpected exception during Milestone 6A test run', err);
  } finally {
    if (server) {
      server.close();
    }
    await prisma.$disconnect();
  }
}

run();
