/**
 * Milestone 1 Self-Verification Test Suite
 * Tests Core Utilities & Blockchain SHA-256 Engine
 */

const { calculateDistanceKm } = require('../../src/utils/haversine.util');
const { SAFE_COD_SPOTS } = require('../../src/constants/cod_spots');
const { ApiError } = require('../../src/utils/response.util');
const {
  calculateBlockHash,
  createGenesisBlockData,
  verifyProductChain,
  GENESIS_PREVIOUS_HASH,
} = require('../../src/utils/blockchain.util');

let passedTests = 0;
let totalTests = 0;

function assert(condition, testName) {
  totalTests++;
  if (condition) {
    console.log(`  ✅ [PASS] ${testName}`);
    passedTests++;
  } else {
    console.error(`  ❌ [FAIL] ${testName}`);
    process.exitCode = 1;
  }
}

async function runTests() {
  console.log('🧪 Running Milestone 1 Verification Suite...\n');

  // 1. Test Haversine Distance Calculation
  console.log('--- 1. Testing Haversine Utility ---');
  // Coordinates from M Bloc Space to Margo City Depok
  const distance = calculateDistanceKm(-6.2432, 106.7978, -6.3731, 106.8346);
  assert(typeof distance === 'number', 'Returns a number for valid coordinates');
  assert(distance > 14 && distance < 16, `Calculates reasonable distance (~14.9 km): actual ${distance} km`);
  assert(calculateDistanceKm(null, 106.7, -6.2, 106.8) === null, 'Returns null for invalid/null coordinates');

  // 2. Test Safe COD Spots
  console.log('\n--- 2. Testing Safe COD Spots Constants ---');
  assert(Array.isArray(SAFE_COD_SPOTS) && SAFE_COD_SPOTS.length === 5, 'Contains exactly 5 verified Safe COD Spots');
  const allSpotsValid = SAFE_COD_SPOTS.every(
    (s) => s.id && s.name && s.address && typeof s.latitude === 'number' && typeof s.longitude === 'number'
  );
  assert(allSpotsValid, 'All COD Spots have required fields (id, name, address, latitude, longitude)');

  // 3. Test ApiError and Response Envelope
  console.log('\n--- 3. Testing Response Utility & ApiError ---');
  const err = new ApiError(404, 'NOT_FOUND', 'Barang tidak ditemukan');
  assert(err instanceof Error && err.statusCode === 404 && err.code === 'NOT_FOUND', 'ApiError constructs properly');

  // 4. Test Blockchain Utility (Genesis Block & Single Block Chain)
  console.log('\n--- 4. Testing Blockchain Engine (Genesis Block) ---');
  const mockProductId = 'p0000000-0000-0000-0000-000000000001';
  const mockSellerId = 's0000000-0000-0000-0000-000000000001';
  const genesisData = createGenesisBlockData({
    productId: mockProductId,
    sellerId: mockSellerId,
    priceIdr: 1250000.00,
    conditionSnapshot: 'Used - Very Good',
  });

  assert(genesisData.blockIndex === 0, 'Genesis blockIndex is 0');
  assert(genesisData.previousHash === GENESIS_PREVIOUS_HASH, 'Genesis previousHash is 64 zeros');
  assert(genesisData.currentHash.length === 64, 'Genesis currentHash is 64-char SHA-256');

  // Verification of untampered Genesis Block
  const genesisVerify = verifyProductChain([genesisData]);
  assert(genesisVerify.isValid === true && genesisVerify.status === 'VERIFIED', 'Untampered Genesis Block verifies as VERIFIED');
  assert(genesisVerify.totalBlocks === 1, 'Chain contains 1 block');

  // 5. Test Blockchain Tamper Detection (Modify 1 Rupiah in memory)
  console.log('\n--- 5. Testing Blockchain Tamper Detection (Price Tampering) ---');
  const tamperedGenesis = {
    ...genesisData,
    priceIdr: 1250001.00, // Altered by 1 Rupiah!
  };
  const tamperedVerify = verifyProductChain([tamperedGenesis]);
  assert(tamperedVerify.isValid === false && tamperedVerify.status === 'TAMPERED', 'Altered price (1 IDR) causes chain status TAMPERED');
  assert(tamperedVerify.chain[0].isHashValid === false, 'Tampered block is flagged with isHashValid === false');

  // 6. Test Multi-Block Chain Verification (Block #0 -> Block #1)
  console.log('\n--- 6. Testing Multi-Block Ownership Transfer Chain ---');
  const mockBuyerId = 'b0000000-0000-0000-0000-000000000001';
  const block1Time = new Date(Date.now() + 1000);
  const block1Hash = calculateBlockHash({
    blockIndex: 1,
    timestampIso: block1Time.toISOString(),
    productId: mockProductId,
    sellerId: mockSellerId,
    buyerId: mockBuyerId,
    priceIdr: 1250000.00,
    conditionSnapshot: 'Used - Very Good',
    previousHash: genesisData.currentHash,
  });

  const block1Data = {
    productId: mockProductId,
    blockIndex: 1,
    timestamp: block1Time,
    sellerId: mockSellerId,
    buyerId: mockBuyerId,
    priceIdr: 1250000.00,
    conditionSnapshot: 'Used - Very Good',
    previousHash: genesisData.currentHash,
    currentHash: block1Hash,
  };

  const multiBlockVerify = verifyProductChain([genesisData, block1Data]);
  assert(multiBlockVerify.isValid === true && multiBlockVerify.status === 'VERIFIED', 'Multi-block chain (Genesis -> Block 1) is VERIFIED');
  assert(multiBlockVerify.totalBlocks === 2, 'Total blocks is 2');

  // 7. Test Multi-Block Broken Link Tampering (Broken previousHash link)
  console.log('\n--- 7. Testing Broken Chain Link Detection ---');
  const brokenBlock1 = {
    ...block1Data,
    previousHash: 'f'.repeat(64), // Invalid broken link
  };
  const brokenLinkVerify = verifyProductChain([genesisData, brokenBlock1]);
  assert(brokenLinkVerify.isValid === false && brokenLinkVerify.status === 'TAMPERED', 'Broken previousHash link causes TAMPERED');
  assert(brokenLinkVerify.chain[1].isPreviousHashValid === false, 'Block 1 is flagged with isPreviousHashValid === false');

  // 8. Try database integration if available
  console.log('\n--- 8. Optional Database Connection Test ---');
  try {
    const prisma = require('../../src/config/prisma');
    const userCount = await prisma.user.count();
    console.log(`  ℹ️ Connected to PostgreSQL! Total Users in DB: ${userCount}`);

    const relistedProduct = await prisma.product.findFirst({
      where: { title: { contains: 'Pink Floyd' } },
      include: { blockchain: true },
    });

    if (relistedProduct && relistedProduct.blockchain.length > 0) {
      const dbVerify = verifyProductChain(relistedProduct.blockchain);
      assert(dbVerify.isValid === true && dbVerify.status === 'VERIFIED', `DB Relisted Product Chain (${dbVerify.totalBlocks} blocks) is VERIFIED`);
    } else {
      console.log('  ℹ️ Seed data not found in DB yet (run: npx prisma db seed)');
    }
    await prisma.$disconnect();
  } catch (dbErr) {
    console.log('  ℹ️ Database not yet migrated/connected. Run: npx prisma migrate dev --name init');
  }

  // Summary
  console.log('\n=============================================');
  console.log(`🏁 Test Summary: ${passedTests}/${totalTests} tests passed.`);
  if (passedTests === totalTests) {
    console.log('🎉 All Milestone 1 Unit Tests Passed Successfully!');
  } else {
    console.error('⚠️ Some tests failed. Please check logs above.');
  }
  console.log('=============================================\n');
}

runTests();
