const rateLimit = require('express-rate-limit');

const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: process.env.NODE_ENV === 'production' ? 20 : 1000, // relaxed in development/testing
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) => {
    res.status(429).json({
      success: false,
      data: null,
      error: {
        code: 'TOO_MANY_ATTEMPTS',
        message: 'Terlalu banyak percobaan autentikasi. Silakan coba lagi setelah 15 menit.',
      },
    });
  },
});

const aiLimiter = rateLimit({
  windowMs: 5 * 60 * 1000, // 5 minutes
  max: 15, // limit each IP to 15 AI requests per windowMs
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) => {
    res.status(429).json({
      success: false,
      data: null,
      error: {
        code: 'AI_RATE_LIMIT',
        message: 'Batas penggunaan Gemini AI tercapai. Harap tunggu beberapa menit sebelum mencoba lagi.',
      },
    });
  },
});

const visualSearchLimiter = rateLimit({
  windowMs: 5 * 60 * 1000,
  max: 40, // image embedding is cheap compared to a generation call
  standardHeaders: true,
  legacyHeaders: false,
  handler: (req, res) => {
    res.status(429).json({
      success: false,
      data: null,
      error: {
        code: 'AI_RATE_LIMIT',
        message: 'Batas pencarian visual tercapai. Harap tunggu beberapa menit sebelum mencoba lagi.',
      },
    });
  },
});

module.exports = {
  aiLimiter,
  authLimiter,
  visualSearchLimiter,
};
