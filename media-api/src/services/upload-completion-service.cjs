const {
  randomUUID,
} = require('node:crypto');

const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const {
  db,
} = require('../config/firebase.cjs');

const {
  MEDIA_CONFIG,
  MEDIA_LIMITS,
} = require('../config/media.cjs');

const {
  UploadSessionError,
} = require('./upload-session-service.cjs');

const {
  validSessionId,
} = require('./upload-authorization-service.cjs');

const {
  normalizeQuota,
  completeQuota,
} = require('./media-quota-service.cjs');

const {
  verifyFile,
} = require('./file-verification-service.cjs');

const {
  downloadUploadedFile,
  createFinalizedObjectKey,
  storeFinalizedFile,
} = require('./finalized-storage-service.cjs');

// ==========================================
// VALIDATE OWNER AND PROPERTY
// ==========================================

function assertAccess({
  owner,
  property,
  ownerId,
}) {
  if (
    !owner ||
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

  if (
    !property ||
    property.ownerId !== ownerId ||
    property.isRestricted === true
  ) {
    throw new UploadSessionError(
      'Property access denied.',
      403
    );
  }
}

// ==========================================
// CLAIM UPLOAD COMPLETION
// ==========================================

async function claimCompletion({
  ownerId,
  sessionId,
}) {
  if (!validSessionId(sessionId)) {
    throw new UploadSessionError(
      'Invalid upload session ID.'
    );
  }

  const sessionRef = db
    .collection(
      MEDIA_CONFIG.sessionsCollection
    )
    .doc(sessionId);

  const processingId = randomUUID();

  return db.runTransaction(
    async transaction => {
      const sessionSnapshot =
        await transaction.get(sessionRef);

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

      const propertyRef = db
        .collection('rooms')
        .doc(session.propertyId);

      const ownerRef = db
        .collection('users')
        .doc(ownerId);

      const mediaRef = propertyRef
        .collection('media')
        .doc(session.mediaId);

      const [
        ownerSnapshot,
        propertySnapshot,
        mediaSnapshot,
      ] = await Promise.all([
        transaction.get(ownerRef),

        transaction.get(propertyRef),

        transaction.get(mediaRef),
      ]);

      assertAccess({
        owner: ownerSnapshot.data(),

        property: propertySnapshot.data(),

        ownerId,
      });

      if (!mediaSnapshot.exists) {
        throw new UploadSessionError(
          'Media reservation not found.',
          409
        );
      }

      const media = mediaSnapshot.data();

      if (
        session.status === 'completed' &&
        media.status === 'ready'
      ) {
        return {
          alreadyCompleted: true,

          sessionId,

          mediaId: session.mediaId,

          propertyId: session.propertyId,
        };
      }

      if (
        session.status !== 'pending' ||
        session.quotaReserved !== true ||
        session.uploadUrlIssued !== true ||
        media.status !== 'pending'
      ) {
        throw new UploadSessionError(
          'Upload cannot be completed.',
          409,
          'INVALID_SESSION_STATE'
        );
      }

      if (
        session.expiresAt.toMillis() <=
        Date.now()
      ) {
        throw new UploadSessionError(
          'Upload session has expired.',
          410,
          'SESSION_EXPIRED'
        );
      }

      if (
        media.ownerId !== ownerId ||
        media.propertyId !== session.propertyId ||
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

      const finalizedObjectKey =
        createFinalizedObjectKey({
          ownerId,

          propertyId: session.propertyId,

          mediaId: session.mediaId,

          // Cloudinary resolves the delivery
          // resource type from the key extension,
          // so videos keep their real format.
          extension:
            session.mediaType === 'video'
              ? 'mp4'
              : 'webp',
        });

      // Allow the download, up to five minutes of video transcoding,
      // and the finalized cloud upload before recovery can claim the work.
      const processingExpiresAt =
        Timestamp.fromMillis(
          Date.now() + 12 * 60 * 1000
        );

      transaction.update(sessionRef, {
        status: 'processing',

        processingId,

        finalizedObjectKey,

        processingExpiresAt,

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      transaction.update(mediaRef, {
        status: 'processing',

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        ...session,

        sessionId,

        processingId,

        finalizedObjectKey,

        alreadyCompleted: false,
      };
    }
  );
}

// ==========================================
// COMMIT VERIFIED MEDIA
// ==========================================

async function commitCompletion({
  claim,
  verified,
  stored,
}) {
  const sessionRef = db
    .collection(
      MEDIA_CONFIG.sessionsCollection
    )
    .doc(claim.sessionId);

  const propertyRef = db
    .collection('rooms')
    .doc(claim.propertyId);

  const mediaRef = propertyRef
    .collection('media')
    .doc(claim.mediaId);

  const ownerRef = db
    .collection('users')
    .doc(claim.ownerId);

  const quotaRef = db
    .collection(
      MEDIA_CONFIG.quotasCollection
    )
    .doc(claim.propertyId);

  const cleanupRef = db
    .collection(
      MEDIA_CONFIG.cleanupCollection
    )
    .doc(`upload-${claim.sessionId}`);

  return db.runTransaction(
    async transaction => {
      const [
        sessionSnapshot,
        propertySnapshot,
        ownerSnapshot,
        mediaSnapshot,
        quotaSnapshot,
      ] = await Promise.all([
        transaction.get(sessionRef),

        transaction.get(propertyRef),

        transaction.get(ownerRef),

        transaction.get(mediaRef),

        transaction.get(quotaRef),
      ]);

      assertAccess({
        owner: ownerSnapshot.data(),

        property: propertySnapshot.data(),

        ownerId: claim.ownerId,
      });

      const session =
        sessionSnapshot.data();

      const media =
        mediaSnapshot.data();

      if (
        !session ||
        !media ||
        !quotaSnapshot.exists ||
        session.status !== 'processing' ||
        session.processingId !== claim.processingId ||
        session.quotaReserved !== true ||
        session.processingExpiresAt.toMillis() <= Date.now() ||
        media.status !== 'processing' ||
        media.ownerId !== claim.ownerId ||
        session.finalizedObjectKey !== stored.objectKey
      ) {
        throw new UploadSessionError(
          'Completion reservation is no longer valid.',
          409
        );
      }

      const quota = normalizeQuota(
        quotaSnapshot.data(),

        claim.propertyId,

        claim.ownerId
      );

      const completedQuota =
        completeQuota(quota);

      // Preserve the original reserved byte
      // count for quota accounting.

      transaction.update(quotaRef, {
        ...completedQuota,

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      transaction.update(mediaRef, {
        status: 'ready',

        objectKey: stored.objectKey,

        storageVersionId:
          stored.versionId,

        contentType:
          verified.contentType,

        fileSize:
          verified.fileSize,

        reservedBytes:
          claim.fileSize,

        width: verified.width,

        height: verified.height,

        durationSeconds:
          verified.durationSeconds,

        errorMessage: '',

        expiresAt: null,

        uploadedAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      transaction.update(sessionRef, {
        status: 'completed',

        quotaReserved: false,

        finalizedVersionId:
          stored.versionId,

        completedAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      // Do not remove the temporary object
      // while its signed URL may still work.

      transaction.set(cleanupRef, {
        sessionId: claim.sessionId,

        propertyId: claim.propertyId,

        ownerId: claim.ownerId,

        objectKey: claim.objectKey,

        type: 'temporary_upload',

        status: 'pending',

        attempts: 0,

        notBefore: Timestamp.fromMillis(
          session.expiresAt.toMillis() +
            15 * 60 * 1000
        ),

        createdAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        sessionId: claim.sessionId,

        mediaId: claim.mediaId,

        propertyId: claim.propertyId,

        status: 'ready',

        fileSize: verified.fileSize,

        width: verified.width,

        height: verified.height,

        contentType:
          verified.contentType,
      };
    }
  );
}

// ==========================================
// COMPLETE UPLOAD
// ==========================================

async function recoverFailedProcessing(claim) {
  const sessionRef = db
    .collection(MEDIA_CONFIG.sessionsCollection)
    .doc(claim.sessionId);

  const mediaRef = db
    .collection('rooms')
    .doc(claim.propertyId)
    .collection('media')
    .doc(claim.mediaId);

  await db.runTransaction(async tx => {
    const [ss, ms] = await Promise.all([
      tx.get(sessionRef),
      tx.get(mediaRef)
    ]);

    const s = ss.data();
    const m = ms.data();

    if (
      !s || !m ||
      s.status !== 'processing' ||
      s.processingId !== claim.processingId ||
      !s.expiresAt ||
      s.expiresAt.toMillis() <= Date.now() ||
      s.quotaReserved !== true ||
      s.ownerId !== claim.ownerId ||
      s.propertyId !== claim.propertyId ||
      s.mediaId !== claim.mediaId ||
      m.status !== 'processing' ||
      m.ownerId !== claim.ownerId ||
      m.propertyId !== claim.propertyId
    ) return;

    tx.update(sessionRef, {
      status: 'pending',
      processingId: FieldValue.delete(),
      processingExpiresAt: FieldValue.delete(),
      finalizedObjectKey: FieldValue.delete(),
      updatedAt: FieldValue.serverTimestamp()
    });

    tx.update(mediaRef, {
      status: 'pending',
      errorMessage: 'Processing failed. Retry required.',
      updatedAt: FieldValue.serverTimestamp()
    });
  });
}

async function completeUpload({
  ownerId,
  sessionId,
}) {
  const claim = await claimCompletion({
    ownerId,
    sessionId,
  });

  if (claim.alreadyCompleted) {
    return {
      ...claim,

      status: 'ready',
    };
  }

  let verified;
  try {
  const uploaded =
    await downloadUploadedFile({
      objectKey: claim.objectKey,

      maximumBytes:
        MEDIA_LIMITS[claim.mediaType]
          .maximumBytes,
    });

  verified = await verifyFile({
    buffer: uploaded.buffer,

    mediaType: claim.mediaType,

    contentType: claim.contentType,

    expectedSize: claim.fileSize,
  });

  // Until actual-byte quota reconciliation
  // is implemented, do not exceed the
  // original reserved byte count.

  if (verified.fileSize > claim.fileSize) {
    throw new UploadSessionError(
      'Processed file exceeds reserved storage.',
      422,
      'RESERVED_STORAGE_EXCEEDED'
    );
  }

  } catch (error) {
    try {
      await recoverFailedProcessing(claim);
    } catch (recoveryError) {
      console.error(
        'Upload recovery failed:',
        recoveryError.message
      );
    }

    throw error;
  }

  const stored = await storeFinalizedFile({
    objectKey:
      claim.finalizedObjectKey,

    buffer:
      verified.buffer,

    contentType:
      verified.contentType,
  });

  return commitCompletion({
    claim,

    verified,

    stored,
  });
}

module.exports = {
  completeUpload,
};
