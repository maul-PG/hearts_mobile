const RISK_WINDOW_DAYS = 90;
const DAY_MS = 24 * 60 * 60 * 1000;

function riskWindowStart(now = new Date()) {
  return new Date(now.getTime() - RISK_WINDOW_DAYS * DAY_MS);
}

async function getBuyerRiskSummary(db, userId, now = new Date()) {
  const windowStart = riskWindowStart(now);
  const [noShowCount, lastNoShow] = await Promise.all([
    db.order.count({
      where: { buyerId: userId, buyerNoShow: true, disputedAt: { gte: windowStart } },
    }),
    db.order.findFirst({
      where: { buyerId: userId, buyerNoShow: true },
      orderBy: { disputedAt: 'desc' },
      select: { disputedAt: true },
    }),
  ]);

  const lastNoShowAt = lastNoShow?.disputedAt ?? null;
  const expiresAt = lastNoShowAt
    ? new Date(lastNoShowAt.getTime() + RISK_WINDOW_DAYS * DAY_MS)
    : null;

  return {
    windowDays: RISK_WINDOW_DAYS,
    noShowCount,
    lastNoShowAt,
    expiresAt,
    active: noShowCount > 0,
  };
}

module.exports = { RISK_WINDOW_DAYS, DAY_MS, riskWindowStart, getBuyerRiskSummary };
