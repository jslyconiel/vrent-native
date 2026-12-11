
'use strict';

const express = require('express');

const {
  LocationVerificationError,
  createPropertyLocationVerificationService,
} = require(
  '../services/property-location-verification-service.cjs',
);

function createPropertyLocationRoutes({
  db,
  auth,
  serverTimestamp,
}) {
  if (!auth || typeof auth.verifyIdToken !== 'function') {
    throw new Error('Firebase Admin Auth is required.');
  }

  const router = express.Router();

  const service =
    createPropertyLocationVerificationService({
      db,
      serverTimestamp,
    });

  // ==========================================
  // RESPONSE SECURITY
  // ==========================================

  router.use((req, res, next) => {
    res.setHeader(
      'Cache-Control',
      'no-store, private',
    );

    res.setHeader(
      'X-Content-Type-Options',
      'nosniff',
    );

    next();
  });

  // ==========================================
  // FIREBASE AUTHENTICATION
  // ==========================================

  async function authenticate(req, res, next) {
    const authorization =
      req.headers.authorization;

    if (
      typeof authorization !== 'string' ||
      !/^Bearer\s+\S+$/i.test(authorization)
    ) {
      return res.status(401).json({
        success: false,
        code: 'authentication_required',
        message: 'Authentication is required.',
      });
    }

    const token = authorization
      .replace(/^Bearer\s+/i, '')
      .trim();

    if (!token || token.length > 16384) {
      return res.status(401).json({
        success: false,
        code: 'invalid_token',
        message: 'Invalid authentication token.',
      });
    }

    try {
      // Check whether the token has been revoked.
      const decoded = await auth.verifyIdToken(
        token,
        true,
      );

      if (!decoded.uid) {
        return res.status(401).json({
          success: false,
          code: 'invalid_identity',
          message: 'Invalid authenticated identity.',
        });
      }

      req.locationUser = {
        uid: decoded.uid,
      };

      return next();
    } catch (error) {
      const authenticationErrors = [
        'auth/id-token-expired',
        'auth/id-token-revoked',
        'auth/invalid-id-token',
        'auth/argument-error',
        'auth/user-disabled',
        'auth/user-not-found',
      ];

      if (
        authenticationErrors.includes(error?.code)
      ) {
        return res.status(401).json({
          success: false,
          code: 'authentication_failed',
          message:
            'Your session is invalid or expired. ' +
            'Please sign in again.',
        });
      }

      return res.status(503).json({
        success: false,
        code: 'authentication_unavailable',
        message:
          'Authentication is temporarily unavailable.',
      });
    }
  }

  // ==========================================
  // ERROR HANDLING
  // ==========================================

  function handleError(error, res) {
    if (error instanceof LocationVerificationError) {
      return res.status(error.statusCode).json({
        success: false,
        code: error.code,
        message: error.message,
      });
    }

    // Do not expose tokens, stack traces,
    // credentials or private property data.

    console.error(
      '[Location API]',
      error?.code ?? 'internal_error',
    );

    return res.status(500).json({
      success: false,
      code: 'internal_error',
      message:
        'Unable to process the location request.',
    });
  }

  // ==========================================
  // GET LOCATION CONFIGURATION
  // ==========================================

  router.get(
    '/location/config',
    authenticate,
    (req, res) => {
      try {
        const config =
          service.getLocationVerificationConfig();

        return res.status(200).json({
          success: true,
          data: config,
        });
      } catch (error) {
        return handleError(error, res);
      }
    },
  );

  // ==========================================
  // GET PROPERTY VERIFICATION STATUS
  // ==========================================

  router.get(
    '/properties/:propertyId/location/status',
    authenticate,
    async (req, res) => {
      try {
        const result =
          await service.getPropertyLocationStatus({
            uid: req.locationUser.uid,
            propertyId: req.params.propertyId,
          });

        return res.status(200).json({
          success: true,
          data: result,
        });
      } catch (error) {
        return handleError(error, res);
      }
    },
  );

  // ==========================================
  // VERIFY PROPERTY LOCATION
  // ==========================================

  router.post(
    '/properties/:propertyId/location/verify',
    authenticate,
    async (req, res) => {
      try {
        // Coordinates, owner IDs and addresses
        // must come from Firestore, not the client.

        const body = req.body;

        if (
          body !== undefined &&
          (
            body === null ||
            typeof body !== 'object' ||
            Array.isArray(body) ||
            Object.keys(body).length > 0
          )
        ) {
          return res.status(400).json({
            success: false,
            code: 'unexpected_request_body',
            message:
              'Location verification does not ' +
              'accept client-supplied property data.',
          });
        }

        const result =
          await service.verifyPropertyLocation({
            uid: req.locationUser.uid,
            propertyId: req.params.propertyId,
          });

        return res.status(200).json({
          success: true,
          data: result,
        });
      } catch (error) {
        return handleError(error, res);
      }
    },
  );

  return router;
}

module.exports = {
  createPropertyLocationRoutes,
};
