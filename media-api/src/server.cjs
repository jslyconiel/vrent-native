
require('dotenv').config();

const express = require('express');
const cors = require('cors');
const helmet = require('helmet');

const {
  rateLimit,
} = require('express-rate-limit');

// ==========================================
// FIREBASE CONFIGURATION
// ==========================================

const {
  useEmulators,
} = require('./config/firebase.cjs');

const {
  getFirestore,
  FieldValue,
} = require('firebase-admin/firestore');

const {
  getAuth,
} = require('firebase-admin/auth');

// ==========================================
// STORAGE SERVICE
// ==========================================

const {
  checkStorageConnection,
} = require('./services/storage-service.cjs');

// ==========================================
// API ROUTES
// ==========================================

const mediaRoutes =
  require('./routes/media.cjs');

const {
  createPropertyLocationRoutes,
} = require(
  './routes/property-location-routes.cjs'
);

const {
  createPaymentRoutes,
} = require(
  './routes/payment-routes.cjs'
);

const {
  createAnnouncementRoutes,
} = require(
  './routes/announcement-routes.cjs'
);

const {
  createSystemAnnouncementRoutes,
} = require(
  './routes/system-announcement-routes.cjs'
);

// ==========================================
// FIREBASE SERVICES
// ==========================================

const db = getFirestore();

const auth = getAuth();

// ==========================================
// EXPRESS CONFIGURATION
// ==========================================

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

// ==========================================
// CORS
// ==========================================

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
        development &&
        /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/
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

// ==========================================
// REQUEST BODY
// ==========================================

app.use(
  express.json({
    limit: '32kb',
  })
);

// ==========================================
// GLOBAL RATE LIMIT
// ==========================================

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

app.get('/health', async (req, res) => {
  const {
    UPLOAD_POLICY,
  } = require('./config/upload-policy.cjs');

  const {
    getStatus,
  } = require('./services/free-tier-guard-service.cjs');

  const {
    getLocationVerificationConfig,
  } = require(
    './services/property-location-verification-service.cjs'
  );

  const locationConfig =
    getLocationVerificationConfig();

  const freeTierGuard = await getStatus();
  const { videoAvailability } = require('./services/video-availability-service.cjs');
  const video = await videoAvailability.getStatus();

  res.json({
    success: true,

    service: 'VRent Media API',

    version: '1.0.0',

    environment:
      development
        ? 'development'
        : 'production',

    firebaseEmulators: useEmulators,

    uploadEnabled:
      UPLOAD_POLICY.enabled &&
      freeTierGuard.checked &&
      freeTierGuard.allowed,

    uploadRequested:
      UPLOAD_POLICY.requestedEnabled,

    freeTierGuard: {
      enabled: freeTierGuard.enabled,
      allowed: freeTierGuard.allowed,
      checked: freeTierGuard.checked,
    },

    videoEnabled: video.enabled,
    videoChecked: video.checked,
    videoDisabledReason: video.reason,

    locationVerificationEnabled:
      locationConfig.verificationEnabled,

    geographicBoundaryReady:
      locationConfig.boundaryReady,

    barangayDirectoryReady:
      locationConfig.barangayDirectoryReady,

    serviceArea: {
      city: locationConfig.city,

      province: locationConfig.province,

      country: locationConfig.country,
    },
  });
});

// ==========================================
// MEDIA ROUTES
// ==========================================

app.use('/api/media', mediaRoutes);

// ==========================================
// PROPERTY LOCATION ROUTES
// ==========================================

app.use(
  '/api',
  createPropertyLocationRoutes({
    db,

    auth,

    serverTimestamp: () =>
      FieldValue.serverTimestamp(),
  })
);

// ==========================================
// PAYMENT ROUTES
// ==========================================

app.use(
  '/',
  createPaymentRoutes({
    db,
    auth,
  })
);

// ==========================================
// ANNOUNCEMENT ROUTES
// ==========================================

app.use(
  '/',
  createAnnouncementRoutes({
    db,
    auth,
  })
);

app.use(
  '/',
  createSystemAnnouncementRoutes({
    db,
    auth,
  })
);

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
    let storageConnected = false;

    try {
      storageConnected = await checkStorageConnection();
    } catch (error) {
      console.error(
        '[WARN] Cloudinary unavailable:',
        error.name,
        error.message
      );
      console.error(
        '[WARN] Media uploads remain fail-closed.'
      );
    }

    // ======================================
    // MEDIA DELETION WORKER
    // ======================================

    const {
      startDeletionWorker,
    } = require(
      './services/media-deletion-worker.cjs'
    );

    startDeletionWorker();

    // ======================================
    // MEDIA CLEANUP WORKER
    // ======================================

    require('./services/cleanup-worker.cjs')
      .startCleanupWorker();

    if (storageConnected) {
      console.log(
        '[OK] Cloudinary storage connected.'
      );
    } else {
      console.log(
        '[WARN] Cloudinary storage unavailable; uploads disabled.'
      );
    }

    // ======================================
    // LOCATION CONFIGURATION
    // ======================================

    const {
      getLocationVerificationConfig,
    } = require(
      './services/property-location-verification-service.cjs'
    );

    const locationConfig =
      getLocationVerificationConfig();

    const {
      UPLOAD_POLICY,
    } = require(
      './config/upload-policy.cjs'
    );

    // MEDIA_API_HOST=0.0.0.0 lets a phone on the same Wi-Fi reach a
    // development server; by default development stays on loopback.
    const host = process.env.MEDIA_API_HOST
      || (development ? '127.0.0.1' : '0.0.0.0');

    app.listen(PORT, host, () => {
      console.log('');

      console.log(
        '======================================'
      );

      console.log('VRent Media & Location API');

      console.log(
        '======================================'
      );

      console.log(
        `Server: http://${host}:${PORT}`
      );

      console.log(
        `Firebase emulators: ${useEmulators}`
      );

      console.log(
        `Upload issuance: ${
          UPLOAD_POLICY.enabled
            ? 'Enabled'
            : 'Disabled'
        }`
      );

      console.log(
        `Location verification: ${
          locationConfig.verificationEnabled
            ? 'Enabled'
            : 'Disabled'
        }`
      );

      console.log(
        `Geographic boundary: ${
          locationConfig.boundaryReady
            ? 'Ready'
            : 'Unavailable'
        }`
      );

      console.log(
        `Barangay directory: ${
          locationConfig.barangayDirectoryReady
            ? 'Ready'
            : 'Unavailable'
        }`
      );

      console.log(
        'Service area: Oroquieta City'
      );

      console.log(
        'Province: Misamis Occidental'
      );

      console.log(
        'Country: Philippines'
      );

      console.log(
        '======================================'
      );

      console.log('');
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
