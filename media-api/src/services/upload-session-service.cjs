const {
  randomUUID,
} = require('node:crypto');

const {
  Timestamp,
  FieldValue,
} = require('firebase-admin/firestore');

const {
  db,
} = require('../config/firebase.cjs');

const {
  MEDIA_CONFIG,
} = require('../config/media.cjs');

const {
  validateMedia,
  validPropertyId,
} = require('./media-validation.cjs');

const {
  createObjectKey,
} = require('./storage-service.cjs');

const {
  normalizeQuota,
  reserveQuota,
  quotaSummary,
} = require('./media-quota-service.cjs');

// ==========================================
// UPLOAD SESSION ERROR
// ==========================================

class UploadSessionError extends Error {
  constructor(
    message,
    statusCode = 400,
    code = 'UPLOAD_SESSION_ERROR'
  ) {
    super(message);

    this.name = 'UploadSessionError';

    this.statusCode = statusCode;

    this.code = code;
  }
}

// ==========================================
// FILE NAME VALIDATION
// ==========================================

function sanitizeFileName(value) {
  if (typeof value !== 'string') {
    throw new UploadSessionError(
      'File name is required.'
    );
  }

  const name = value
    .split(/[\\/]/)
    .pop()
    .replace(/[\x00-\x1F\x7F]/g, '')
    .trim();

  if (
    !name ||
    name === '.' ||
    name === '..' ||
    name.length >
      MEDIA_CONFIG.maximumFileNameLength
  ) {
    throw new UploadSessionError(
      'Invalid file name.'
    );
  }

  return name;
}

// ==========================================
// CAPTION VALIDATION
// ==========================================

function sanitizeCaption(value) {
  if (value === undefined || value === null) {
    return '';
  }

  if (typeof value !== 'string') {
    throw new UploadSessionError(
      'Invalid media caption.'
    );
  }

  const caption = value.trim();

  if (
    caption.length >
    MEDIA_CONFIG.maximumCaptionLength
  ) {
    throw new UploadSessionError(
      'Media caption is too long.'
    );
  }

  return caption;
}

// ==========================================
// CREATE UPLOAD RESERVATION
// ==========================================

async function createUploadSession({
  ownerId,
  propertyId,
  mediaType,
  contentType,
  fileSize,
  fileName,
  caption,
}) {
  if (
    typeof ownerId !== 'string' ||
    !ownerId
  ) {
    throw new UploadSessionError(
      'Owner authentication required.',
      401
    );
  }

  if (!validPropertyId(propertyId)) {
    throw new UploadSessionError(
      'Invalid property ID.'
    );
  }

  const safeFileName =
    sanitizeFileName(fileName);

  const safeCaption =
    sanitizeCaption(caption);

  let validation;

  try {
    validation = validateMedia({
      mediaType,
      contentType,
      fileSize,
    });
  } catch (error) {
    throw new UploadSessionError(
      error.message,
      400,
      'INVALID_MEDIA'
    );
  }

  const {
    mediaId,
    objectKey,
  } = createObjectKey({
    ownerId,
    propertyId,
    mediaType,
    extension: validation.extension,
  });

  const sessionId = randomUUID();

  const propertyRef = db
    .collection(
      MEDIA_CONFIG.propertiesCollection
    )
    .doc(propertyId);

  const ownerRef = db
    .collection('users')
    .doc(ownerId);

  const mediaRef = propertyRef
    .collection(
      MEDIA_CONFIG.mediaCollection
    )
    .doc(mediaId);

  const sessionRef = db
    .collection(
      MEDIA_CONFIG.sessionsCollection
    )
    .doc(sessionId);

  const quotaRef = db
    .collection(
      MEDIA_CONFIG.quotasCollection
    )
    .doc(propertyId);

  return db.runTransaction(
    async transaction => {
      // All reads happen before writes.

      const [
        ownerSnapshot,
        propertySnapshot,
        quotaSnapshot,
      ] = await Promise.all([
        transaction.get(ownerRef),

        transaction.get(propertyRef),

        transaction.get(quotaRef),
      ]);

      // ==================================
      // VERIFY OWNER ACCOUNT
      // ==================================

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
          'An active verified owner is required.',
          403
        );
      }

      // ==================================
      // VERIFY PROPERTY OWNERSHIP
      // ==================================

      if (!propertySnapshot.exists) {
        throw new UploadSessionError(
          'Property not found.',
          404
        );
      }

      const property =
        propertySnapshot.data();

      if (property.ownerId !== ownerId) {
        throw new UploadSessionError(
          'You do not own this property.',
          403
        );
      }

      if (property.isRestricted === true) {
        throw new UploadSessionError(
          'This property is restricted.',
          403
        );
      }

      // ==================================
      // RESERVE QUOTA
      // ==================================

      const currentQuota = normalizeQuota(
        quotaSnapshot.exists
          ? quotaSnapshot.data()
          : null,

        propertyId,

        ownerId
      );

      const nextQuota = reserveQuota(
        currentQuota,
        mediaType,
        fileSize
      );

      const expiresAt = Timestamp.fromMillis(
        Date.now() +
          MEDIA_CONFIG.uploadSessionSeconds *
            1000
      );

      // ==================================
      // CREATE MEDIA DOCUMENT
      // ==================================

      transaction.create(mediaRef, {
        propertyId,

        ownerId,

        type: mediaType,

        status: 'pending',

        objectKey,

        thumbnailObjectKey: '',

        fileName: safeFileName,

        contentType,

        fileSize,

        width: 0,

        height: 0,

        durationSeconds: 0,

        caption: safeCaption,

        errorMessage: '',

        sortOrder: Date.now(),

        isCover: false,

        createdAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),

        uploadedAt: null,

        expiresAt,
      });

      // ==================================
      // CREATE PRIVATE SESSION
      // ==================================

      transaction.create(sessionRef, {
        sessionId,

        mediaId,

        propertyId,

        ownerId,

        mediaType,

        objectKey,

        contentType,

        fileSize,

        status: 'pending',

        quotaReserved: true,

        uploadUrlIssued: false,

        createdAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),

        expiresAt,

        completedAt: null,

        releasedAt: null,
      });

      // ==================================
      // SAVE UPDATED QUOTA
      // ==================================

      transaction.set(quotaRef, {
        ...nextQuota,

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        sessionId,

        mediaId,

        propertyId,

        mediaType,

        objectKey,

        contentType,

        fileSize,

        expiresAt:
          expiresAt.toDate().toISOString(),

        quota:
          quotaSummary(nextQuota),
      };
    }
  );
}

// ==========================================
// GET OWNER QUOTA
// ==========================================

async function getPropertyQuota({
  ownerId,
  propertyId,
}) {
  if (!validPropertyId(propertyId)) {
    throw new UploadSessionError(
      'Invalid property ID.'
    );
  }

  return db.runTransaction(
    async transaction => {
      const propertyRef = db
        .collection(
          MEDIA_CONFIG.propertiesCollection
        )
        .doc(propertyId);

      const quotaRef = db
        .collection(
          MEDIA_CONFIG.quotasCollection
        )
        .doc(propertyId);

      const ownerRef = db
        .collection('users')
        .doc(ownerId);

      const [
        propertySnapshot,
        quotaSnapshot,
        ownerSnapshot,
      ] = await Promise.all([
        transaction.get(propertyRef),

        transaction.get(quotaRef),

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
        owner.isSuspended !== false
      ) {
        throw new UploadSessionError(
          'Owner access required.',
          403
        );
      }

      if (!propertySnapshot.exists) {
        throw new UploadSessionError(
          'Property not found.',
          404
        );
      }

      if (
        propertySnapshot.data().ownerId !==
        ownerId
      ) {
        throw new UploadSessionError(
          'You do not own this property.',
          403
        );
      }

      const quota = normalizeQuota(
        quotaSnapshot.exists
          ? quotaSnapshot.data()
          : null,

        propertyId,

        ownerId
      );

      return quotaSummary(quota);
    }
  );
}

module.exports = {
  UploadSessionError,
  sanitizeFileName,
  sanitizeCaption,
  createUploadSession,
  getPropertyQuota,
};