require('dotenv').config();

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');

const {
  rateLimit,
} = require('express-rate-limit');

const {
  useEmulators,
} = require('./config/firebase.cjs');

const {
  checkStorageConnection,
} = require('./services/storage-service.cjs');

const mediaRoutes =
  require('./routes/media.cjs');

const app = express();

const PORT = Number(
  process.env.PORT || 8787
);

const development =
  process.env.NODE_ENV !== 'production';

const allowedOrigins = (
  process.env.ALLOWED_ORIGINS || ''
)
  .split(',')
  .map(value => value.trim())
  .filter(Boolean);

app.disable('x-powered-by');

app.use(helmet());

app.use(
  cors({
    origin(origin, callback) {
      if (!origin) {
        return callback(null, true);
      }

      if (allowedOrigins.includes(origin)) {
        return callback(null, true);
      }

      if (
        development
        && /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/
          .test(origin)
      ) {
        return callback(null, true);
      }

      return callback(
        new Error('Origin not allowed.')
      );
    },

    methods: [
      'GET',
      'POST',
      'OPTIONS',
    ],

    allowedHeaders: [
      'Content-Type',
      'Authorization',
    ],
  })
);

app.use(
  express.json({
    limit: '32kb',
  })
);

app.use(
  rateLimit({
    windowMs: 15 * 60 * 1000,
    limit: 100,
    standardHeaders: true,
    legacyHeaders: false,

    message: {
      success: false,
      message:
        'Too many requests. Try again later.',
    },
  })
);

// ==========================================
// HEALTH CHECK
// ==========================================

app.get('/health', (req, res) => {
  res.json({
    success: true,

    service: 'VRent Media API',

    version: '1.0.0',

    environment:
      development
        ? 'development'
        : 'production',

    firebaseEmulators: useEmulators,

    uploadEnabled: require('./config/upload-policy.cjs').UPLOAD_POLICY.enabled,
  });
});

// ==========================================
// MEDIA ROUTES
// ==========================================

app.use('/api/media', mediaRoutes);

// ==========================================
// NOT FOUND
// ==========================================

app.use((req, res) => {
  res.status(404).json({
    success: false,
    message: 'Endpoint not found.',
  });
});

// ==========================================
// ERROR HANDLER
// ==========================================

app.use((error, req, res, next) => {
  console.error(
    'API error:',
    error.name
  );

  if (res.headersSent) {
    return next(error);
  }

  res.status(
    error.message === 'Origin not allowed.'
      ? 403
      : error.status || 500
  ).json({
    success: false,
    message: 'Request could not be processed.',
  });
});

// ==========================================
// START SERVER
// ==========================================

async function start() {
  try {
    await checkStorageConnection();

    const {
  startDeletionWorker,
} = require(
  './services/media-deletion-worker.cjs'
);

startDeletionWorker();

    require('./services/cleanup-worker.cjs')
      .startCleanupWorker();

    console.log(
      '[OK] Backblaze B2 connected.'
    );

    const host = development
      ? '127.0.0.1'
      : '0.0.0.0';

    app.listen(PORT, host, () => {
      console.log('');
      console.log('==============================');
      console.log('VRent Media API');
      console.log('==============================');

      console.log(
        `Server: http://${host}:${PORT}`
      );

      console.log(
        `Firebase emulators: ${useEmulators}`
      );

      console.log(
        'Upload issuance: Disabled'
      );

      console.log('==============================');
    });
  } catch (error) {
    console.error(
      'Media API startup failed:',
      error.name,
      error.message
    );

    process.exit(1);
  }
}

start();