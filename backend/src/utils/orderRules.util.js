const COD_QR_TTL_MS = 5 * 60 * 1000;
const ORDER_DEADLINE_MS = 3 * 24 * 60 * 60 * 1000;
const AUTO_RELEASE_MS = 48 * 60 * 60 * 1000;

function isCodQrExpired(displayedAt, now = Date.now()) {
  if (!displayedAt) return true;
  return now - new Date(displayedAt).getTime() > COD_QR_TTL_MS;
}

function isOrderDeadlineExpired(deadlineAt, now = Date.now()) {
  return Boolean(deadlineAt) && now >= new Date(deadlineAt).getTime();
}

function isAutoReleaseDue(deliveredAt, now = Date.now()) {
  return Boolean(deliveredAt) && now - new Date(deliveredAt).getTime() >= AUTO_RELEASE_MS;
}

module.exports = { COD_QR_TTL_MS, ORDER_DEADLINE_MS, AUTO_RELEASE_MS, isCodQrExpired, isOrderDeadlineExpired, isAutoReleaseDue };
