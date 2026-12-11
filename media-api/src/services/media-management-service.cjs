const {
  FieldValue,
} = require('firebase-admin/firestore');

const {
  GetObjectCommand,
} = require('@aws-sdk/client-s3');

const {
  getSignedUrl,
} = require('@aws-sdk/s3-request-presigner');

const {
  db,
} = require('../config/firebase.cjs');

const {
  storage,
  bucket,
} = require('../config/storage.cjs');

const {
  validPropertyId,
} = require('./media-validation.cjs');

// ========================================
// MANAGEMENT ERROR
// ========================================

class MediaManagementError extends Error {
  constructor(
    message,
    statusCode = 400,
    code = 'MEDIA_MANAGEMENT_ERROR',
  ) {
    super(message);

    this.name = 'MediaManagementError';
    this.statusCode = statusCode;
    this.code = code;
  }
}

// ========================================
// VALIDATION
// ========================================

function validateIds(propertyId, mediaId) {
  if (!validPropertyId(propertyId)) {
    throw new MediaManagementError(
      'Invalid property ID.',
      400,
      'INVALID_PROPERTY_ID',
    );
  }

  if (
    typeof mediaId !== 'string' ||
    !/^[A-Za-z0-9_-]{1,128}$/.test(mediaId)
  ) {
    throw new MediaManagementError(
      'Invalid media ID.',
      400,
      'INVALID_MEDIA_ID',
    );
  }
}

function validateCaption(caption) {
  if (typeof caption !== 'string') {
    throw new MediaManagementError(
      'Caption must be a string.',
      400,
      'INVALID_CAPTION',
    );
  }

  const normalized = caption.trim();

  if (normalized.length > 500) {
    throw new MediaManagementError(
      'Caption cannot exceed 500 characters.',
      400,
      'INVALID_CAPTION',
    );
  }

  return normalized;
}

// ========================================
// FIRESTORE REFERENCES
// ========================================

function getReferences(
  userId,
  propertyId,
  mediaId,
) {
  validateIds(propertyId, mediaId);

  const propertyRef = db
    .collection('rooms')
    .doc(propertyId);

  const mediaCollection = propertyRef
    .collection('media');

  return {
    userRef: db
      .collection('users')
      .doc(userId),

    propertyRef,

    mediaCollection,

    mediaRef: mediaCollection.doc(mediaId),
  };
}

// ========================================
// ACCOUNT VALIDATION
// ========================================

function assertActiveAccount(user, userId) {
  if (
    !user ||
    user.uid !== userId ||
    user.isSuspended !== false
  ) {
    throw new MediaManagementError(
      'Account access denied.',
      403,
      'ACCOUNT_ACCESS_DENIED',
    );
  }
}

// ========================================
// OWNER ACCESS
// ========================================

function assertOwnerAccess({
  user,
  property,
  media,
  ownerId,
  propertyId,
}) {
  assertActiveAccount(user, ownerId);

  if (
    user.role !== 'owner' ||
    user.isVerified !== true
  ) {
    throw new MediaManagementError(
      'A verified owner account is required.',
      403,
      'OWNER_VERIFICATION_REQUIRED',
    );
  }

  if (
    !property ||
    property.ownerId !== ownerId
  ) {
    throw new MediaManagementError(
      'Property not found.',
      404,
      'PROPERTY_NOT_FOUND',
    );
  }

  if (property.isRestricted === true) {
    throw new MediaManagementError(
      'This property is restricted.',
      403,
      'PROPERTY_RESTRICTED',
    );
  }

  if (
    !media ||
    media.ownerId !== ownerId ||
    media.propertyId !== propertyId
  ) {
    throw new MediaManagementError(
      'Media not found.',
      404,
      'MEDIA_NOT_FOUND',
    );
  }
}

function assertReadyMedia(media) {
  if (media.status !== 'ready') {
    throw new MediaManagementError(
      'Only ready media can be managed.',
      409,
      'MEDIA_NOT_READY',
    );
  }
}

// ========================================
// UPDATE CAPTION
// ========================================

async function updateMediaCaption({
  ownerId,
  propertyId,
  mediaId,
  caption,
}) {
  const normalizedCaption =
    validateCaption(caption);

  const refs = getReferences(
    ownerId,
    propertyId,
    mediaId,
  );

  return db.runTransaction(
    async (transaction) => {
      const userSnapshot =
        await transaction.get(refs.userRef);

      const propertySnapshot =
        await transaction.get(refs.propertyRef);

      const mediaSnapshot =
        await transaction.get(refs.mediaRef);

      const user = userSnapshot.data();

      const property = propertySnapshot.data();

      const media = mediaSnapshot.data();

      assertOwnerAccess({
        user,
        property,
        media,
        ownerId,
        propertyId,
      });

      assertReadyMedia(media);

      transaction.update(refs.mediaRef, {
        caption: normalizedCaption,

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        propertyId,
        mediaId,
        caption: normalizedCaption,
      };
    },
  );
}

// ========================================
// SET COVER PHOTOGRAPH
// ========================================

async function setCoverPhotograph({
  ownerId,
  propertyId,
  mediaId,
}) {
  const refs = getReferences(
    ownerId,
    propertyId,
    mediaId,
  );

  return db.runTransaction(
    async (transaction) => {
      const userSnapshot =
        await transaction.get(refs.userRef);

      const propertySnapshot =
        await transaction.get(refs.propertyRef);

      const mediaSnapshot =
        await transaction.get(refs.mediaRef);

      const user = userSnapshot.data();

      const property = propertySnapshot.data();

      const media = mediaSnapshot.data();

      assertOwnerAccess({
        user,
        property,
        media,
        ownerId,
        propertyId,
      });

      assertReadyMedia(media);

      if (media.type !== 'image') {
        throw new MediaManagementError(
          'Only photographs can be selected as cover.',
          400,
          'INVALID_COVER_TYPE',
        );
      }

      const existingCovers =
        await transaction.get(
          refs.mediaCollection.where(
            'isCover',
            '==',
            true,
          ),
        );

      for (const document of existingCovers.docs) {
        if (document.id !== mediaId) {
          transaction.update(document.ref, {
            isCover: false,

            updatedAt:
              FieldValue.serverTimestamp(),
          });
        }
      }

      transaction.update(refs.mediaRef, {
        isCover: true,

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      // Updating the parent document also
      // serializes competing cover selections.

      transaction.update(refs.propertyRef, {
        coverMediaId: mediaId,

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        propertyId,
        mediaId,
        isCover: true,
      };
    },
  );
}

// ========================================
// PRIVATE MEDIA VIEWING URL
// ========================================

async function getMediaViewingUrl({
  userId,
  propertyId,
  mediaId,
}) {
  const refs = getReferences(
    userId,
    propertyId,
    mediaId,
  );

  const authorizedMedia =
    await db.runTransaction(
      async (transaction) => {
        const userSnapshot =
          await transaction.get(refs.userRef);

        const propertySnapshot =
          await transaction.get(refs.propertyRef);

        const mediaSnapshot =
          await transaction.get(refs.mediaRef);

        const user = userSnapshot.data();

        const property =
          propertySnapshot.data();

        const media = mediaSnapshot.data();

        assertActiveAccount(user, userId);

        if (
          !property ||
          !media ||
          media.propertyId !== propertyId ||
          media.ownerId !== property.ownerId
        ) {
          throw new MediaManagementError(
            'Media not found.',
            404,
            'MEDIA_NOT_FOUND',
          );
        }

        const isOwner =
          user.role === 'owner' &&
          property.ownerId === userId;

        const isAdministrator =
          user.role === 'admin' ||
          user.role === 'super_admin';

        const canViewPublished =
          (
            user.role === 'renter' ||
            user.role === 'owner'
          ) &&
          property.isPublished === true &&
          property.isRestricted !== true;

        if (
          !isOwner &&
          !isAdministrator &&
          !canViewPublished
        ) {
          throw new MediaManagementError(
            'Media not found.',
            404,
            'MEDIA_NOT_FOUND',
          );
        }

        assertReadyMedia(media);

        const expectedPrefix =
          `properties/${encodeURIComponent(
            property.ownerId,
          )}/${propertyId}/finalized/${mediaId}/`;

        if (
          typeof media.objectKey !== 'string' ||
          !media.objectKey.startsWith(
            expectedPrefix,
          )
        ) {
          throw new MediaManagementError(
            'Media storage reference is invalid.',
            409,
            'INVALID_STORAGE_REFERENCE',
          );
        }

        if (
          typeof media.storageVersionId !== 'string' ||
          media.storageVersionId.length === 0
        ) {
          throw new MediaManagementError(
            'Media storage version is unavailable.',
            409,
            'STORAGE_VERSION_REQUIRED',
          );
        }

        return {
          objectKey: media.objectKey,
          versionId: media.storageVersionId,
          contentType: media.contentType,
        };
      },
    );

  const expiresIn = 300;

  const command = new GetObjectCommand({
    Bucket: bucket,

    Key: authorizedMedia.objectKey,

    VersionId: authorizedMedia.versionId,
  });

  const url = await getSignedUrl(
    storage,
    command,
    {
      expiresIn,
    },
  );

  return {
    propertyId,

    mediaId,

    url,

    contentType: authorizedMedia.contentType,

    expiresIn,

    expiresAt: new Date(
      Date.now() + expiresIn * 1000,
    ).toISOString(),
  };
}

// ========================================
// EXPORTS
// ========================================

module.exports = {
  MediaManagementError,

  validateIds,

  validateCaption,

  updateMediaCaption,

  setCoverPhotograph,

  getMediaViewingUrl,
};