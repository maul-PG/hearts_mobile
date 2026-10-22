const { syncAuctionStates } = require('../services/auction.service');

const INTERVAL_MS = 30 * 1000;

let timer = null;
let isRunning = false;

async function tick() {
  if (isRunning) return;
  isRunning = true;
  try {
    await syncAuctionStates();
  } catch (error) {
    console.error('Auction scheduler tick failed:', error);
  } finally {
    isRunning = false;
  }
}

function startAuctionScheduler() {
  if (timer) return;
  tick();
  timer = setInterval(tick, INTERVAL_MS);
  if (typeof timer.unref === 'function') timer.unref();
  console.log(`[INFO] Auction scheduler started (${INTERVAL_MS / 1000}s interval).`);
}

function stopAuctionScheduler() {
  if (!timer) return;
  clearInterval(timer);
  timer = null;
  console.log('[INFO] Auction scheduler stopped.');
}

module.exports = {
  startAuctionScheduler,
  stopAuctionScheduler,
};
