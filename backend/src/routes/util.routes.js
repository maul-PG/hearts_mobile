const express = require('express');
const { sendSuccess, sendError } = require('../utils/response.util');
const prisma = require('../config/prisma');
const { SAFE_COD_SPOTS } = require('../constants/cod_spots');
const {
  SIZE_GROUPS_LIST,
  SIZE_OPTIONS_BY_CATEGORY,
  CATEGORY_SIZE_GROUP,
  ALL_SIZES,
} = require('../constants/productSizes');

const router = express.Router();

// Fallback rates if external API is unreachable or offline
const DEFAULT_FX_RATES = {
  IDR: 1,
  USD: 0.000064,
  GBP: 0.000050,
  EUR: 0.000059,
};

// Cached live FX rates from GitHub Public-APIs (ExchangeRate-API: open.er-api.com)
let cachedLiveRates = { ...DEFAULT_FX_RATES };
let lastFxFetchTime = 0;
const FX_CACHE_TTL_MS = 30 * 60 * 1000; // 30 minutes cache

async function getLiveFxRates() {
  const now = Date.now();
  if (now - lastFxFetchTime < FX_CACHE_TTL_MS && cachedLiveRates.USD) {
    return cachedLiveRates;
  }

  try {
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 4000);
    let res = await fetch('https://open.er-api.com/v6/latest/IDR', {
      signal: controller.signal,
      headers: { Accept: 'application/json' },
    }).catch(() => null);

    if (!res || !res.ok) {
      res = await fetch('https://api.exchangerate-api.com/v4/latest/IDR', {
        headers: { Accept: 'application/json' },
      }).catch(() => null);
    }
    clearTimeout(timeout);

    if (res && res.ok) {
      const data = await res.json();
      if (data && data.rates) {
        cachedLiveRates = {
          IDR: 1,
          USD: Number(data.rates.USD) || DEFAULT_FX_RATES.USD,
          GBP: Number(data.rates.GBP) || DEFAULT_FX_RATES.GBP,
          EUR: Number(data.rates.EUR) || DEFAULT_FX_RATES.EUR,
        };
        lastFxFetchTime = now;
      }
    }
  } catch (err) {
    // Graceful fallback to cached or default rates
  }

  return cachedLiveRates;
}

// 22. GET /api/utils/meta
router.get('/meta', async (req, res) => {
  try {
    const serverTimeUtc = new Date().toISOString();
    const fxRates = await getLiveFxRates();

    const databaseSpots = await prisma.safeCodSpot.findMany({ where: { isActive: true }, orderBy: [{ city: 'asc' }, { name: 'asc' }] }).catch(() => []);
    return sendSuccess(res, {
      serverTimeUtc,
      fxRates,
      sizeGroups: SIZE_GROUPS_LIST,
      sizeOptionsByCategory: SIZE_OPTIONS_BY_CATEGORY,
      categorySizeGroup: CATEGORY_SIZE_GROUP,
      productSizes: ALL_SIZES,
      codSpots: databaseSpots.length ? databaseSpots : SAFE_COD_SPOTS,
    });
  } catch (error) {
    console.error('GET /utils/meta error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat metadata utilitas.');
  }
});

router.get('/safe-cod-spots', async (_req, res) => {
  try {
    const spots = await prisma.safeCodSpot.findMany({ where: { isActive: true }, orderBy: [{ city: 'asc' }, { name: 'asc' }] });
    return sendSuccess(res, { spots });
  } catch (error) {
    console.error('GET /utils/safe-cod-spots error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat Safe COD Spot.');
  }
});

module.exports = router;
