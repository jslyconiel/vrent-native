const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const {
  db,
} = require('../config/firebase.cjs');

const {
  MEDIA_CONFIG,
} = require('../config/media.cjs');

const {
  normalizeQuota,
  releaseQuota,
} = require('./media-quota-service.cjs');

const CLEANUP_GRACE_MS = 30 * 60 * 1000;

// ==========================================
// RECOVER EXPIRED SESSION
// ==========================================

async function recoverExpiredSession(sessionId) {
  const sessionRef = db
    .collection(MEDIA_CONFIG.sessionsCollection)
    .doc(sessionId);

  return db.runTransaction(async transaction => {
    const snapshot =
      await transaction.get(sessionRef);

    if (!snapshot.exists) {
      return false;
    }

    const session = snapshot.data();

    const now = Date.now();

    const pendingExpired =
      session.status === 'pending' &&
      session.expiresAt.toMillis() <= now;

    const processingExpired =
      session.status === 'processing' &&
      session.processingExpiresAt &&
      session.processingExpiresAt.toMillis() <= now;

    if (!pendingExpired && !processingExpired) {
      return false;
    }

    if (session.quotaReserved !== true) {
      throw new Error(
        'Expired session has invalid quota state.'
      );
    }

    const propertyRef = db
      .collection('rooms')
      .doc(session.propertyId);

    const mediaRef = propertyRef
      .collection('media')
      .doc(session.mediaId);

    const quotaRef = db
      .collection(MEDIA_CONFIG.quotasCollection)
      .doc(session.propertyId);

    const [
      mediaSnapshot,
      quotaSnapshot,
    ] = await Promise.all([
      transaction.get(mediaRef),
      transaction.get(quotaRef),
    ]);

    if (!quotaSnapshot.exists) {
      throw new Error(
        'Media quota document is missing.'
      );
    }

    if (!mediaSnapshot.exists) {
      throw new Error(
        'Media reservation is missing.'
      );
    }

    const media = mediaSnapshot.data();

    if (
      media.ownerId !== session.ownerId ||
      media.propertyId !== session.propertyId ||
      media.objectKey !== session.objectKey ||
      media.type !== session.mediaType ||
      media.fileSize !== session.fileSize ||
      !['pending', 'processing'].includes(
        media.status
      )
    ) {
      throw new Error(
        'Media reservation mismatch.'
      );
    }

    const quota = normalizeQuota(
      quotaSnapshot.data(),
      session.propertyId,
      session.ownerId
    );

    const nextQuota = releaseQuota(
      quota,
      session.mediaType,
      session.fileSize,
      true
    );

    const reason = pendingExpired
      ? 'Upload session expired.'
      : 'Media processing timed out.';

    transaction.update(quotaRef, {
      ...nextQuota,

      updatedAt:
        FieldValue.serverTimestamp(),
    });

    transaction.update(mediaRef, {
      status: 'failed',

      errorMessage: reason,

      expiresAt: null,

      updatedAt:
        FieldValue.serverTimestamp(),
    });

    transaction.update(sessionRef, {
      status: 'expired',

      quotaReserved: false,

      releasedAt:
        FieldValue.serverTimestamp(),

      updatedAt:
        FieldValue.serverTimestamp(),
    });

    const notBefore = Timestamp.fromMillis(
      Math.max(
        now,
        session.expiresAt.toMillis(),
        session.processingExpiresAt
          ?.toMillis() || 0
      ) + CLEANUP_GRACE_MS
    );

    const cleanupRef = db.collection(
      MEDIA_CONFIG.cleanupCollection
    );

    // Remove temporary uploaded object.

    transaction.set(
      cleanupRef.doc(`upload-${sessionId}`),
      {
        sessionId,

        ownerId: session.ownerId,

        propertyId: session.propertyId,

        objectKey: session.objectKey,

        type: 'temporary_upload',

        status: 'pending',

        attempts: 0,

        notBefore,

        createdAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      }
    );

    // Remove abandoned finalized object.

    if (session.finalizedObjectKey) {
      transaction.set(
        cleanupRef.doc(`finalized-${sessionId}`),
        {
          sessionId,

          ownerId: session.ownerId,

          propertyId: session.propertyId,

          objectKey:
            session.finalizedObjectKey,

          type: 'abandoned_finalized',

          status: 'pending',

          attempts: 0,

          notBefore,

          createdAt:
            FieldValue.serverTimestamp(),

          updatedAt:
            FieldValue.serverTimestamp(),
        }
      );
    }

    return true;
  });
}

// ==========================================
// FIND EXPIRED SESSIONS
// ==========================================

async function recoverExpiredSessions() {
  const sessions = db.collection(
    MEDIA_CONFIG.sessionsCollection
  );

  const now = Timestamp.now();

  const [
    pending,
    processing,
  ] = await Promise.all([
    sessions
      .where('status', '==', 'pending')
      .where('expiresAt', '<=', now)
      .limit(50)
      .get(),

    sessions
      .where('status', '==', 'processing')
      .where('processingExpiresAt', '<=', now)
      .limit(50)
      .get(),
  ]);

  let recovered = 0;

  const documents = [
    ...pending.docs,
    ...processing.docs,
  ];

  for (const document of documents) {
    try {
      const result =
        await recoverExpiredSession(
          document.id
        );

      if (result) {
        recovered++;
      }
    } catch (error) {
      console.error(
        'Session recovery failed:',
        document.id,
        error.message
      );
    }
  }

  return recovered;
}

async function cancelUploadSession({
  ownerId,
  sessionId,
}) {
  if (
    typeof ownerId !== 'string' ||
    typeof sessionId !== 'string'
  ) {
    throw new Error('Invalid upload cancellation.');
  }

  const sessionRef = db
    .collection(MEDIA_CONFIG.sessionsCollection)
    .doc(sessionId);

  return db.runTransaction(async transaction => {
    const sessionSnapshot =
      await transaction.get(sessionRef);

    if (!sessionSnapshot.exists) {
      return false;
    }

    const session = sessionSnapshot.data();

    if (
      session.ownerId !== ownerId ||
      !['pending', 'processing'].includes(session.status) ||
      session.quotaReserved !== true
    ) {
      return false;
    }

    const propertyRef = db
      .collection(MEDIA_CONFIG.propertiesCollection)
      .doc(session.propertyId);
    const mediaRef = propertyRef
      .collection(MEDIA_CONFIG.mediaCollection)
      .doc(session.mediaId);
    const quotaRef = db
      .collection(MEDIA_CONFIG.quotasCollection)
      .doc(session.propertyId);

    const [
      propertySnapshot,
      mediaSnapshot,
      quotaSnapshot,
    ] = await Promise.all([
      transaction.get(propertyRef),
      transaction.get(mediaRef),
      transaction.get(quotaRef),
    ]);

    if (
      !propertySnapshot.exists ||
      propertySnapshot.data().ownerId !== ownerId ||
      !mediaSnapshot.exists ||
      !quotaSnapshot.exists
    ) {
      throw new Error('Upload cancellation state is invalid.');
    }

    const media = mediaSnapshot.data();

    if (
      media.ownerId !== ownerId ||
      media.propertyId !== session.propertyId ||
      media.objectKey !== session.objectKey ||
      !['pending', 'processing'].includes(media.status)
    ) {
      throw new Error('Upload reservation mismatch.');
    }

    const nextQuota = releaseQuota(
      normalizeQuota(
        quotaSnapshot.data(),
        session.propertyId,
        ownerId
      ),
      session.mediaType,
      session.fileSize,
      true
    );

    transaction.update(quotaRef, {
      ...nextQuota,
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(mediaRef, {
      status: 'failed',
      errorMessage: 'Upload cancelled by owner.',
      expiresAt: null,
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(sessionRef, {
      status: 'cancelled',
      quotaReserved: false,
      releasedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.set(
      db.collection(MEDIA_CONFIG.cleanupCollection)
        .doc(`upload-${sessionId}`),
      {
        sessionId,
        ownerId,
        propertyId: session.propertyId,
        objectKey: session.objectKey,
        type: 'temporary_upload',
        status: 'pending',
        attempts: 0,
        notBefore: Timestamp.fromMillis(Date.now()),
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      }
    );

    return true;
  });
}

module.exports = {
  recoverExpiredSession,
  recoverExpiredSessions,
  cancelUploadSession,
};