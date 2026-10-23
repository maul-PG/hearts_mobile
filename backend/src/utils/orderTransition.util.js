const { ApiError } = require('./response.util');

const TRANSITIONS = {
  PAID_IN_ESCROW: new Set(['SHIPPED', 'COD_PAID', 'CANCELLED', 'DISPUTED']),
  SHIPPED: new Set(['DELIVERED_PENDING_CONFIRMATION', 'DISPUTED']),
  DELIVERED_PENDING_CONFIRMATION: new Set(['COMPLETED', 'DISPUTED']),
  COD_PAID: new Set(['COD_PROOF_UPLOADED', 'DISPUTED']),
  COD_PROOF_UPLOADED: new Set(['COMPLETED', 'DISPUTED']),
  DISPUTED: new Set(['COMPLETED', 'CANCELLED']),
  COMPLETED: new Set(),
  CANCELLED: new Set(),
};

function assertOrderTransition(current, next) {
  if (current === next) return;
  if (!TRANSITIONS[current]?.has(next)) {
    throw new ApiError(409, 'INVALID_ORDER_TRANSITION', `Perubahan status ${current} ke ${next} tidak diizinkan.`);
  }
}

function canTransition(current, next) {
  return current === next || Boolean(TRANSITIONS[current]?.has(next));
}

module.exports = { TRANSITIONS, assertOrderTransition, canTransition };
