const express = require('express');

const {
  authenticate,
  requireVerifiedOwner,
} = require('../middleware/authenticate.cjs');

const {
  db,
} = require('../config/firebase.cjs');

const {
  MEDIA_LIMITS,
  MEDIA_CONFIG,
} = require('../config/media.cjs');

const {
  UPLOAD_POLICY,
} = require('../config/upload-policy.cjs');

const {
  validateMedia,
  validPropertyId,
} = require('../services/media-validation.cjs');

const {
  createUploadSession,
  getPropertyQuota,
} = require('../services/upload-session-service.cjs');

const {
  authorizeSessionUpload,
} = require(
  '../services/upload-authorization-service.cjs'
);

const {
  assertUploadAllowed,
  getStatus,
} = require(
  '../services/free-tier-guard-service.cjs'
);

const { videoAvailability } = require('../services/video-availability-service.cjs');

const router = express.Router();

// ==========================================
// ERROR RESPONSE
// ==========================================

function sendError(res, error) {
  const statusCode =
    Number.isInteger(error.statusCode) &&
    error.statusCode >= 400 &&
    error.statusCode < 500
      ? error.statusCode
      : error.statusCode === 503
        ? 503
        : 500;

  if (statusCode === 500) {
    console.error(
      'Media API error:',
      error.name,
      error.code || ''
    );
  }

  return res.status(statusCode).json({
    success: false,

    code:
      statusCode === 500
        ? 'INTERNAL_SERVER_ERROR'
        : error.code || 'MEDIA_ERROR',

    message:
      statusCode === 500
        ? 'An unexpected media error occurred.'
        : error.message,
  });
}

// ==========================================
// REQUIRE UPLOAD PIPELINE
// ==========================================

function requireUploadsEnabled(
  req,
  res,
  next
) {
  if (!UPLOAD_POLICY.enabled) {
    return res.status(503).json({
      success: false,

      code: 'UPLOAD_DISABLED',

      message:
        'Media uploads are temporarily disabled.',
    });
  }

  next();
}

// ==========================================
// GET MEDIA CONFIGURATION
// ==========================================

router.get(
  '/config',

  authenticate,

  async (req, res) => {
    try {
      const freeTierGuard = await getStatus();
      const video = await videoAvailability.getStatus();

      return res.json({
        success: true,

        uploadEnabled:
          UPLOAD_POLICY.enabled &&
          freeTierGuard.checked &&
          freeTierGuard.allowed,

        freeTierGuard,

        videoEnabled: video.enabled,
        videoDisabledReason: video.reason,

        limits:
          MEDIA_LIMITS,

        maximumPropertyBytes:
          MEDIA_CONFIG.maximumPropertyBytes,

        maximumPendingUploads:
          MEDIA_CONFIG.maximumPendingUploads,

        uploadSessionSeconds:
          MEDIA_CONFIG.uploadSessionSeconds,

        uploadUrlSeconds:
          UPLOAD_POLICY.urlSeconds,
      });
    } catch (error) {
      return sendError(res, error);
    }
  }
);

// ==========================================
// CHECK UPLOAD ELIGIBILITY
// ==========================================

router.post(
  '/authorize',

  authenticate,

  requireVerifiedOwner,

  async (req, res) => {
    try {
      const {
        propertyId,
        mediaType,
        contentType,
        fileSize,
      } = req.body || {};

      if (!validPropertyId(propertyId)) {
        return res.status(400).json({
          success: false,

          message:
            'Invalid property ID.',
        });
      }

      let validation;

      try {
        validation = validateMedia({
          mediaType,
          contentType,
          fileSize,
        });
      } catch (error) {
        return res.status(400).json({
          success: false,

          message:
            error.message,
        });
      }

      const snapshot = await db
        .collection('rooms')
        .doc(propertyId)
        .get();

      if (!snapshot.exists) {
        return res.status(404).json({
          success: false,

          message:
            'Property not found.',
        });
      }

      const property =
        snapshot.data();

      if (
        property.ownerId !== req.user.uid ||
        property.isRestricted === true
      ) {
        return res.status(403).json({
          success: false,

          message:
            'Property access denied.',
        });
      }

      return res.json({
        success: true,

        eligible: true,

        uploadEnabled:
          UPLOAD_POLICY.enabled,

        propertyId,

        mediaType,

        contentType,

        fileSize,

        extension:
          validation.extension,

        maximumBytes:
          validation.maximumBytes,

        message:
          'Media eligibility verified.',
      });
    } catch (error) {
      return sendError(res, error);
    }
  }
);

// ==========================================
// GET PROPERTY QUOTA
// ==========================================

router.get(
  '/quota/:propertyId',

  authenticate,

  async (req, res) => {
    try {
      const quota = await getPropertyQuota({
        ownerId:
          req.user.uid,

        propertyId:
          req.params.propertyId,
      });

      return res.json({
        success: true,

        propertyId:
          req.params.propertyId,

        quota,
      });
    } catch (error) {
      return sendError(res, error);
    }
  }
);

// ==========================================
// CREATE UPLOAD SESSION
// ==========================================

router.post(
  '/sessions',

  authenticate,

  requireVerifiedOwner,

  requireUploadsEnabled,

  async (req, res) => {
    try {
      const {
        propertyId,
        mediaType,
        contentType,
        fileSize,
        fileName,
        caption,
      } = req.body || {};

      if (mediaType === 'video') {
        const video = await videoAvailability.getStatus();
        if (!video.enabled) {
          return res.status(503).json({
            success: false,
            code: 'VIDEO_DISABLED',
            message: video.reason,
          });
        }
      }

      await assertUploadAllowed({
        mediaType,
        fileSize: Number(fileSize) || 0,
      });

      const session =
        await createUploadSession({
          ownerId:
            req.user.uid,

          propertyId,

          mediaType,

          contentType,

          fileSize,

          fileName,

          caption,
        });

      return res.status(201).json({
        success: true,

        session,
      });
    } catch (error) {
      return sendError(res, error);
    }
  }
);

// ==========================================
// ISSUE TEMPORARY UPLOAD URL
// ==========================================

router.post(
  '/sessions/:sessionId/upload-url',

  authenticate,

  requireVerifiedOwner,

  requireUploadsEnabled,

  async (req, res) => {
    try {
      const result =
        await authorizeSessionUpload({
          ownerId:
            req.user.uid,

          sessionId:
            req.params.sessionId,
        });

      res.set(
        'Cache-Control',
        'no-store'
      );

      return res.json({
        success: true,

        ...result,
      });
    } catch (error) {
      return sendError(res, error);
    }
  }
);

// CANCEL UPLOAD AND RESTORE QUOTA

router.post(
  '/sessions/:sessionId/cancel',
  authenticate,
  requireVerifiedOwner,
  async (req, res) => {
    try {
      const {
        cancelUploadSession,
      } = require(
        '../services/session-recovery-service.cjs'
      );

      const cancelled =
        await cancelUploadSession({
          ownerId: req.user.uid,
          sessionId: req.params.sessionId,
        });

      return res.json({
        success: true,
        cancelled,
      });
    } catch (error) {
      return sendError(res, error);
    }
  }
);

// ==========================================
// COMPLETE UPLOAD
// ==========================================

router.post(
  '/sessions/:sessionId/complete',

  authenticate,

  requireVerifiedOwner,

  requireUploadsEnabled,

  async (req, res) => {
    try {
      const {
        completeUpload,
      } = require(
        '../services/upload-completion-service.cjs'
      );

      const result = await completeUpload({
        ownerId: req.user.uid,

        sessionId: req.params.sessionId,
      });

      return res.json({
        success: true,

        media: result,
      });
    } catch (error) {
      return sendError(res, error);
    }
  }
);


// PHASE 6.5.3 MEDIA MANAGEMENT

const {
  updateMediaCaption,
  setCoverPhotograph,
  getMediaViewingUrl,
} = require(
  '../services/media-management-service.cjs'
);

// UPDATE CAPTION

router.post(
  '/properties/:propertyId/items/:mediaId/caption',
  authenticate,
  requireVerifiedOwner,
  async (req, res) => {
    try {
      const media = await updateMediaCaption({
        ownerId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,

        caption: req.body?.caption,
      });

      res.set('Cache-Control', 'no-store');

      return res.json({
        success: true,
        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);

// SET COVER PHOTOGRAPH

router.post(
  '/properties/:propertyId/items/:mediaId/cover',
  authenticate,
  requireVerifiedOwner,
  async (req, res) => {
    try {
      const media = await setCoverPhotograph({
        ownerId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,
      });

      res.set('Cache-Control', 'no-store');

      return res.json({
        success: true,
        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);

// PRIVATE VIEWING URL

router.get(
  '/properties/:propertyId/items/:mediaId/view-url',
  authenticate,
  async (req, res) => {
    try {
      const media = await getMediaViewingUrl({
        userId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,
      });

      res.set('Cache-Control', 'no-store');

      return res.json({
        success: true,
        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);


// PHASE 6.5.3 MEDIA DELETION

router.post(
  '/properties/:propertyId/items/:mediaId/delete',

  authenticate,

  requireVerifiedOwner,

  async (req, res) => {
    try {
      const {
        DELETION_POLICY,
      } = require(
        '../config/deletion-policy.cjs'
      );

      if (!DELETION_POLICY.enabled) {
        return res.status(503).json({
          success: false,

          code: 'DELETION_DISABLED',

          message:
            'Media deletion is temporarily unavailable.',
        });
      }

      const {
        requestMediaDeletion,
      } = require(
        '../services/media-deletion-service.cjs'
      );

      const media = await requestMediaDeletion({
        ownerId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,
      });

      res.set('Cache-Control', 'no-store');

      return res.status(202).json({
        success: true,

        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);

module.exports = router;