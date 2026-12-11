const {
  FieldValue,
} = require('firebase-admin/firestore');

const {
  db,
} = require('../config/firebase.cjs');

const {
  MEDIA_CONFIG,
} = require('../config/media.cjs');

const {
  UPLOAD_POLICY,
} = require('../config/upload-policy.cjs');

const {
  UploadSessionError,
} = require('./upload-session-service.cjs');

const {
  createUploadUrl,
} = require('./storage-service.cjs');

// ==========================================
// VALIDATE SESSION ID
// ==========================================

function validSessionId(value) {
  return (
    typeof value === 'string' &&
    /^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/i
      .test(value)
  );
}

// ==========================================
// AUTHORIZE SIGNED UPLOAD
// ==========================================

async function authorizeSessionUpload({
  ownerId,
  sessionId,
}) {
  if (!UPLOAD_POLICY.enabled) {
    throw new UploadSessionError(
      'Media uploads are temporarily disabled.',
      503,
      'UPLOAD_DISABLED'
    );
  }

  if (!validSessionId(sessionId)) {
    throw new UploadSessionError(
      'Invalid upload session ID.',
      400,
      'INVALID_SESSION_ID'
    );
  }

  const sessionRef = db
    .collection(
      MEDIA_CONFIG.sessionsCollection
    )
    .doc(sessionId);

  const ownerRef = db
    .collection('users')
    .doc(ownerId);

  const reservation = await db.runTransaction(
    async transaction => {
      const [
        sessionSnapshot,
        ownerSnapshot,
      ] = await Promise.all([
        transaction.get(sessionRef),

        transaction.get(ownerRef),
      ]);

      if (!ownerSnapshot.exists) {
        throw new UploadSessionError(
          'Owner profile not found.',
          403
        );
      }

      const owner = ownerSnapshot.data();

      if (
        owner.uid !== ownerId ||
        owner.role !== 'owner' ||
        owner.isVerified !== true ||
        owner.isSuspended !== false
      ) {
        throw new UploadSessionError(
          'Verified owner access required.',
          403
        );
      }

      if (!sessionSnapshot.exists) {
        throw new UploadSessionError(
          'Upload session not found.',
          404
        );
      }

      const session =
        sessionSnapshot.data();

      if (session.ownerId !== ownerId) {
        throw new UploadSessionError(
          'Upload session not found.',
          404
        );
      }

      if (
        session.status !== 'pending' ||
        session.quotaReserved !== true
      ) {
        throw new UploadSessionError(
          'Upload session is not available.',
          409,
          'INVALID_SESSION_STATE'
        );
      }

      if (session.uploadUrlIssued === true) {
        throw new UploadSessionError(
          'An upload URL has already been issued.',
          409,
          'UPLOAD_URL_ALREADY_ISSUED'
        );
      }

      const remainingSeconds = Math.floor(
        (
          session.expiresAt.toMillis() -
          Date.now()
        ) / 1000
      );

      if (remainingSeconds < 60) {
        throw new UploadSessionError(
          'Upload session has expired or is near expiration.',
          410,
          'SESSION_EXPIRED'
        );
      }

      const propertyRef = db
        .collection(
          MEDIA_CONFIG.propertiesCollection
        )
        .doc(session.propertyId);

      const mediaRef = propertyRef
        .collection(
          MEDIA_CONFIG.mediaCollection
        )
        .doc(session.mediaId);

      const [
        propertySnapshot,
        mediaSnapshot,
      ] = await Promise.all([
        transaction.get(propertyRef),

        transaction.get(mediaRef),
      ]);

      if (!propertySnapshot.exists) {
        throw new UploadSessionError(
          'Property not found.',
          404
        );
      }

      const property =
        propertySnapshot.data();

      if (
        property.ownerId !== ownerId ||
        property.isRestricted === true
      ) {
        throw new UploadSessionError(
          'Property access denied.',
          403
        );
      }

      if (!mediaSnapshot.exists) {
        throw new UploadSessionError(
          'Media reservation not found.',
          409
        );
      }

      const media = mediaSnapshot.data();

      if (
        media.ownerId !== ownerId ||
        media.propertyId !== session.propertyId ||
        media.status !== 'pending' ||
        media.objectKey !== session.objectKey ||
        media.type !== session.mediaType ||
        media.contentType !== session.contentType ||
        media.fileSize !== session.fileSize
      ) {
        throw new UploadSessionError(
          'Media reservation mismatch.',
          409
        );
      }

      const expiresIn = Math.min(
        UPLOAD_POLICY.urlSeconds,
        remainingSeconds
      );

      // Atomically claim URL issuance.
      // Concurrent requests cannot both claim
      // the same session.

      transaction.update(sessionRef, {
        uploadUrlIssued: true,

        uploadUrlIssuedAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        sessionId,

        mediaId:
          session.mediaId,

        propertyId:
          session.propertyId,

        objectKey:
          session.objectKey,

        contentType:
          session.contentType,

        fileSize:
          session.fileSize,

        expiresIn,
      };
    }
  );

  // Signing happens outside the transaction.
  // A signing failure leaves the session
  // reserved for later cleanup.

  const upload = await createUploadUrl({
    objectKey:
      reservation.objectKey,

    contentType:
      reservation.contentType,

    fileSize:
      reservation.fileSize,

    expiresIn:
      reservation.expiresIn,
  });

  return {
    sessionId:
      reservation.sessionId,

    mediaId:
      reservation.mediaId,

    propertyId:
      reservation.propertyId,

    upload,
  };
}

module.exports = {
  validSessionId,
  authorizeSessionUpload,
};