const express = require('express');
const { sendSuccess, sendError } = require('../utils/response.util');
const { SAFE_COD_SPOTS } = require('../constants/cod_spots');

const router = express.Router();

// 22. GET /api/utils/meta
router.get('/meta', (req, res) => {
  try {
    const serverTimeUtc = new Date().toISOString();
    const fxRates = {
      IDR: 1,
      USD: 0.000064,
      GBP: 0.000050,
      EUR: 0.000059,
    };

    return sendSuccess(res, {
      serverTimeUtc,
      fxRates,
      codSpots: SAFE_COD_SPOTS,
    });
  } catch (error) {
    console.error('GET /utils/meta error:', error);
    return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Gagal memuat metadata utilitas.');
  }
});

module.exports = router;
