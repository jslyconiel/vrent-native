const express = require('express');

const {
  createSystemAnnouncementService,
} = require('../services/system-announcement-service.cjs');

function createSystemAnnouncementRoutes({ db, auth }) {

  const router = express.Router();

  const service =
    createSystemAnnouncementService(db);

  function enabled() {
    return (
      process.env.SYSTEM_ANNOUNCEMENTS_ENABLED === 'true' &&
      process.env.USE_FIREBASE_EMULATORS === 'true' &&
      Boolean(process.env.FIRESTORE_EMULATOR_HOST) &&
      Boolean(process.env.FIREBASE_AUTH_EMULATOR_HOST)
    );
  }

  router.post(
    '/system-announcements/:announcementId/publish',
    async (req, res) => {

      res.set('Cache-Control', 'no-store');

      if (!enabled()) {
        return res.status(503).json({
          error: 'System announcement publication unavailable.',
        });
      }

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

      let decoded;

      try {
        decoded = await auth.verifyIdToken(
          token,
          true
        );
      } catch (_) {
        return res.status(401).json({
          error: 'Invalid or expired session.',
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
          await service.publishSystemAnnouncement({
            announcementId,
            adminId: decoded.uid,
          });

        return res.status(200).json({
          success: true,
          ...result,
        });

      } catch (error) {

        console.error(
          'System announcement publication failed.',
          error?.code ?? 'publication_failed'
        );

        return res.status(400).json({
          success: false,
          error: 'Unable to publish system announcement.',
        });
      }
    }
  );

  return router;
}

module.exports = {
  createSystemAnnouncementRoutes,
};
