const assert = require('node:assert/strict');
const { COD_QR_TTL_MS, ORDER_DEADLINE_MS, AUTO_RELEASE_MS, isCodQrExpired, isOrderDeadlineExpired, isAutoReleaseDue } = require('../src/utils/orderRules.util');

const now = Date.parse('2026-10-24T00:00:00.000Z');
assert.equal(ORDER_DEADLINE_MS, 3 * 24 * 60 * 60 * 1000);
assert.equal(isCodQrExpired(new Date(now - COD_QR_TTL_MS + 1), now), false);
assert.equal(isCodQrExpired(new Date(now - COD_QR_TTL_MS - 1), now), true);
assert.equal(isOrderDeadlineExpired(new Date(now - 1), now), true);
assert.equal(isOrderDeadlineExpired(new Date(now + 1), now), false);
assert.equal(isAutoReleaseDue(new Date(now - AUTO_RELEASE_MS), now), true);
assert.equal(isAutoReleaseDue(new Date(now - AUTO_RELEASE_MS + 1), now), false);
console.log('orderRules.test.js passed');
