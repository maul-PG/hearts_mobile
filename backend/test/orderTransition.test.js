const assert = require('node:assert/strict');
const { canTransition, assertOrderTransition } = require('../src/utils/orderTransition.util');

assert.equal(canTransition('PAID_IN_ESCROW', 'SHIPPED'), true);
assert.equal(canTransition('SHIPPED', 'DELIVERED_PENDING_CONFIRMATION'), true);
assert.equal(canTransition('DELIVERED_PENDING_CONFIRMATION', 'COMPLETED'), true);
assert.equal(canTransition('PAID_IN_ESCROW', 'COD_PAID'), true);
assert.equal(canTransition('COD_PAID', 'COD_PROOF_UPLOADED'), true);
assert.equal(canTransition('SHIPPED', 'COMPLETED'), false);
assert.equal(canTransition('COD_PROOF_UPLOADED', 'SHIPPED'), false);
assert.doesNotThrow(() => assertOrderTransition('SHIPPED', 'DELIVERED_PENDING_CONFIRMATION'));
assert.throws(() => assertOrderTransition('SHIPPED', 'COMPLETED'), /tidak diizinkan/);
console.log('orderTransition.test.js passed');
