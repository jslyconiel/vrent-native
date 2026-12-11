const express = require('express');

const {
  createAnnouncementPublicationService,
} = require('../services/announcement-publication-service.cjs');

function createAnnouncementRoutes({ db, auth }) {

  const router = express.Router();

  const publication =
    createAnnouncementPublicationService(db);

  function publicationEnabled() {
    return (
      process.env.OWNER_ANNOUNCEMENTS_ENABLED === 'true' &&
      process.env.USE_FIREBASE_EMULATORS === 'true' &&
      Boolean(process.env.FIRESTORE_EMULATOR_HOST) &&
      Boolean(process.env.FIREBASE_AUTH_EMULATOR_HOST)
    );
  }

  async function authenticate(req, res, next) {
    const authorization = req.headers.authorization;

    if (
      typeof authorization !== 'string' ||
      !authorization.startsWith('Bearer ')
    ) {
      return res.status(401).json({
        error: 'Authentication required.',
      });
    }

    const token = authorization.slice(7).trim();

    if (!token) {
      return res.status(401).json({
        error: 'Authentication required.',
      });
    }

    try {
      const decoded = await auth.verifyIdToken(
        token,
        true
      );

      req.authenticatedUserId = decoded.uid;

      return next();

    } catch (_) {
      return res.status(401).json({
        error: 'Invalid or expired session.',
      });
    }
  }

  router.post(
    '/announcements/:announcementId/publish',
    authenticate,
    async (req, res) => {

      res.set('Cache-Control', 'no-store');

      if (!publicationEnabled()) {
        return res.status(503).json({
          error: 'Announcement publication is unavailable.',
        });
      }

      const announcementId =
        req.params.announcementId;

      if (
        typeof announcementId !== 'string' ||
        !/^[A-Za-z0-9_-]{1,128}$/.test(
          announcementId
        )
      ) {
        return res.status(400).json({
          error: 'Invalid announcement reference.',
        });
      }

      if (
        req.body != null &&
        (
          typeof req.body !== 'object' ||
          Array.isArray(req.body) ||
          Object.keys(req.body).length !== 0
        )
      ) {
        return res.status(400).json({
          error: 'Unexpected request fields.',
        });
      }

      try {

        const result =
          await publication.publishOwnerAnnouncement({
            announcementId,
            ownerId: req.authenticatedUserId,
          });

        return res.status(200).json({
          success: true,
          ...result,
        });

      } catch (error) {

        console.error(
          'Announcement publication failed.',
          error?.code ?? 'publication_failed'
        );

        return res.status(400).json({
          success: false,
          error:
            'Unable to publish announcement. ' +
            'Check ownership, draft status and tenant eligibility.',
        });
      }
    }
  );

  return router;
}

module.exports = {
  createAnnouncementRoutes,
};
