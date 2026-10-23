const dotenv = require('dotenv');

// A stale OS-level GEMINI_API_KEY silently shadowed .env and every Gemini call
// returned 401. In development the project .env is the source of truth; in
// production the injected environment wins and shadowing is reported instead.
const isProduction = process.env.NODE_ENV === 'production';
const inheritedEnv = { ...process.env };
const envResult = dotenv.config({ override: !isProduction });
if (envResult.error) {
  console.warn('[WARN] .env tidak terbaca:', envResult.error.message);
}
if (envResult.parsed) {
  const shadowedKeys = Object.keys(envResult.parsed).filter(
    (key) => inheritedEnv[key] !== undefined && inheritedEnv[key] !== envResult.parsed[key]
  );
  if (shadowedKeys.length > 0) {
    console.warn(
      isProduction
        ? `[WARN] Environment platform menimpa .env untuk: ${shadowedKeys.join(', ')}.`
        : `[WARN] Environment OS menimpa .env untuk: ${shadowedKeys.join(', ')}. Nilai dari .env dipakai.`
    );
  }
}

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const path = require('path');
const { sendSuccess, sendError, ApiError } = require('./utils/response.util');

// Import Route Groups
const authRoutes = require('./routes/auth.routes');
const userRoutes = require('./routes/user.routes');
const productRoutes = require('./routes/product.routes');
const orderRoutes = require('./routes/order.routes');
const blockchainRoutes = require('./routes/blockchain.routes');
const aiRoutes = require('./routes/ai.routes');
const gameRoutes = require('./routes/game.routes');
const utilRoutes = require('./routes/util.routes');
const pamRoutes = require('./routes/pam.routes');
const chatRoutes = require('./routes/chat.routes');
const auctionRoutes = require('./routes/auction.routes');
const adminRoutes = require('./routes/admin.routes');
const { startAuctionScheduler, stopAuctionScheduler } = require('./jobs/auctionScheduler');
const { checkStylistAiHealth } = require('./config/gemini');

const app = express();
const PORT = process.env.PORT || 3000;

// Security & Parsing Middlewares
app.use(helmet({
  crossOriginResourcePolicy: false, // Allow static media to be served cross-origin
}));
app.use(cors());
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Static Media Folder for Uploaded Images
app.use('/uploads', express.static(path.join(__dirname, '../uploads')));

// Root & Health Check Endpoints
app.get('/', (req, res) => {
  return sendSuccess(res, {
    app: 'Hearts Collective REST API',
    version: '2.0.0',
    description: 'C2C Preloved Fashion Marketplace with SHA-256 Blockchain Ledger & In-App Escrow',
  });
});

app.get('/api/health', (req, res) => {
  return sendSuccess(res, {
    status: 'UP',
    serverTimeUtc: new Date().toISOString(),
  });
});

// Register 9 API Route Groups
app.use('/api/auth', authRoutes);
app.use('/api/users', userRoutes);
app.use('/api/products', productRoutes);
app.use('/api/orders', orderRoutes);
app.use('/api/blockchain', blockchainRoutes);
app.use('/api/ai', aiRoutes);
app.use('/api/game', gameRoutes);
app.use('/api/utils', utilRoutes);
app.use('/api/pam-feedback', pamRoutes);
app.use('/api/chat', chatRoutes);
app.use('/api/auctions', auctionRoutes);
app.use('/api/admin', adminRoutes);

// 404 Route Handler
app.use((req, res) => {
  return sendError(res, 404, 'NOT_FOUND', `Endpoint ${req.method} ${req.originalUrl} tidak ditemukan.`);
});

// Global Centralized Error Handler
app.use((err, req, res, next) => {
  if (err instanceof ApiError) {
    return sendError(res, err.statusCode, err.code, err.message);
  }

  // Handle Multer upload errors
  if (err.name === 'MulterError') {
    if (err.code === 'LIMIT_FILE_SIZE') {
      return sendError(res, 400, 'FILE_TOO_LARGE', 'Ukuran berkas melebihi batas maksimal 2MB.');
    }
    return sendError(res, 400, 'UPLOAD_ERROR', err.message);
  }

  console.error('Unhandled Server Error:', err);
  return sendError(res, 500, 'INTERNAL_SERVER_ERROR', 'Terjadi kesalahan internal pada server.');
});

// Only listen if not imported by test suite
if (require.main === module) {
  const server = app.listen(PORT, '0.0.0.0', () => {
    console.log(`[INFO] Hearts Collective API running on http://0.0.0.0:${PORT}`);
    startAuctionScheduler();

    checkStylistAiHealth()
      .then((health) => {
        if (health.live) {
          console.log(`[AI] stylist: LIVE (${health.model})`);
        } else {
          console.warn(`[AI] stylist: FALLBACK (${health.reason}) - model ${health.model}`);
        }
      })
      .catch((error) => console.warn('[AI] stylist health check error:', error.message));
  });

  const shutdown = (signal) => {
    console.log(`[INFO] Received ${signal}, shutting down.`);
    stopAuctionScheduler();
    server.close(() => process.exit(0));
    setTimeout(() => process.exit(1), 10000).unref();
  };

  process.once('SIGTERM', () => shutdown('SIGTERM'));
  process.once('SIGINT', () => shutdown('SIGINT'));
}

module.exports = app;
