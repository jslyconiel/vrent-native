const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const {
  db,
} = require('../config/firebase.cjs');

const {
  validateIds,
  MediaManagementError,
} = require('./media-management-service.cjs');

const {
  normalizeQuota,
  releaseQuota,
} = require('./media-quota-service.cjs');

// ========================================
// VALIDATE FINALIZED STORAGE
// ========================================

function validateDeletionStorage({
  media,
  ownerId,
  propertyId,
  mediaId,
}) {
  const expectedPrefix =
    `properties/${encodeURIComponent(ownerId)}` +
    `/${propertyId}/finalized/${mediaId}/`;

  if (
    typeof media.objectKey !== 'string' ||
    !media.objectKey.startsWith(expectedPrefix) ||
    media.objectKey.length <= expectedPrefix.length
  ) {
    throw new MediaManagementError(
      'Invalid finalized storage reference.',
      409,
      'INVALID_STORAGE_REFERENCE',
    );
  }

  if (
    typeof media.storageVersionId !== 'string' ||
    media.storageVersionId.length === 0
  ) {
    throw new MediaManagementError(
      'Storage version is unavailable.',
      409,
      'STORAGE_VERSION_REQUIRED',
    );
  }

  // Thumbnail deletion will be implemented
  // when thumbnail generation is introduced.

  if (media.thumbnailObjectKey) {
    throw new MediaManagementError(
      'Thumbnail cleanup is not yet supported.',
      409,
      'THUMBNAIL_CLEANUP_REQUIRED',
    );
  }

  if (
    !Number.isSafeInteger(media.reservedBytes) ||
    media.reservedBytes <= 0
  ) {
    throw new MediaManagementError(
      'Reserved storage information is invalid.',
      409,
      'INVALID_RESERVED_BYTES',
    );
  }

  return {
    objectKey: media.objectKey,

    versionId: media.storageVersionId,

    reservedBytes: media.reservedBytes,
  };
}

// ========================================
// SELECT REPLACEMENT COVER
// ========================================

function selectReplacementCover(
  items,
  excludedMediaId,
) {
  const candidates = items.filter(
    (item) =>
      item.id !== excludedMediaId &&
      item.status === 'ready' &&
      item.type === 'image',
  );

  candidates.sort((first, second) => {
    const firstOrder =
      Number.isFinite(first.sortOrder)
        ? first.sortOrder
        : 0;

    const secondOrder =
      Number.isFinite(second.sortOrder)
        ? second.sortOrder
        : 0;

    const comparison =
      firstOrder - secondOrder;

    return comparison !== 0
      ? comparison
      : first.id.localeCompare(second.id);
  });

  return candidates[0] || null;
}

// ========================================
// REQUEST MEDIA DELETION
// ========================================

async function requestMediaDeletion({
  ownerId,
  propertyId,
  mediaId,
}) {
  validateIds(propertyId, mediaId);

  const ownerRef = db
    .collection('users')
    .doc(ownerId);

  const propertyRef = db
    .collection('rooms')
    .doc(propertyId);

  const mediaCollection =
    propertyRef.collection('media');

  const mediaRef =
    mediaCollection.doc(mediaId);

  const quotaRef = db
    .collection('media_quotas')
    .doc(propertyId);

  const taskId =
    `delete-${propertyId}-${mediaId}`;

  const taskRef = db
    .collection('media_deletion_queue')
    .doc(taskId);

  return db.runTransaction(
    async (transaction) => {
      const ownerSnapshot =
        await transaction.get(ownerRef);

      const propertySnapshot =
        await transaction.get(propertyRef);

      const mediaSnapshot =
        await transaction.get(mediaRef);

      const taskSnapshot =
        await transaction.get(taskRef);

      const quotaSnapshot =
        await transaction.get(quotaRef);

      const owner = ownerSnapshot.data();

      const property =
        propertySnapshot.data();

      const media = mediaSnapshot.data();

      if (
        !owner ||
        owner.uid !== ownerId ||
        owner.role !== 'owner' ||
        owner.isVerified !== true ||
        owner.isSuspended !== false
      ) {
        throw new MediaManagementError(
          'A verified owner account is required.',
          403,
          'OWNER_ACCESS_DENIED',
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

      // Repeated requests must not create
      // another deletion task.

      if (
        media.status === 'deleting' ||
        media.status === 'deleted'
      ) {
        return {
          propertyId,
          mediaId,
          taskId,
          status: media.status,
          alreadyRequested: true,
        };
      }

      if (media.status !== 'ready') {
        throw new MediaManagementError(
          'Only ready media can be deleted.',
          409,
          'MEDIA_NOT_READY',
        );
      }

      if (taskSnapshot.exists) {
        throw new MediaManagementError(
          'A conflicting deletion task exists.',
          409,
          'DELETION_TASK_CONFLICT',
        );
      }

      const storage = validateDeletionStorage({
        media,
        ownerId,
        propertyId,
        mediaId,
      });

      if (!quotaSnapshot.exists) {
        throw new MediaManagementError(
          'Storage quota record is missing.',
          409,
          'QUOTA_NOT_FOUND',
        );
      }

      const quota = normalizeQuota(
        quotaSnapshot.data(),
        propertyId,
        ownerId,
      );

      // Validate that quota can eventually
      // be released, without releasing it yet.

      releaseQuota(
        quota,
        media.type,
        storage.reservedBytes,
        false,
      );

      const readyPhotos =
        await transaction.get(
          mediaCollection
            .where('status', '==', 'ready')
            .where('type', '==', 'image'),
        );

      const existingCovers =
        await transaction.get(
          mediaCollection.where(
            'isCover',
            '==',
            true,
          ),
        );

      const replacingCover =
        media.isCover === true ||
        property.coverMediaId === mediaId;

      let replacement = null;

      if (replacingCover) {
        replacement = selectReplacementCover(
          readyPhotos.docs
            .filter(
              (document) =>
                document.data().ownerId === ownerId &&
                document.data().propertyId === propertyId,
            )
            .map((document) => ({
              ...document.data(),
              id: document.id,
            })),
          mediaId,
        );
      }

      // All transaction reads are completed.
      // Firestore writes begin here.

      transaction.update(mediaRef, {
        status: 'deleting',

        isCover: false,

        deletionTaskId: taskId,

        deletionRequestedAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      if (replacingCover) {
        for (const document of existingCovers.docs) {
          if (
            document.id !== mediaId &&
            document.id !== replacement?.id
          ) {
            transaction.update(document.ref, {
              isCover: false,

              updatedAt:
                FieldValue.serverTimestamp(),
            });
          }
        }

        if (replacement) {
          transaction.update(
            mediaCollection.doc(replacement.id),
            {
              isCover: true,

              updatedAt:
                FieldValue.serverTimestamp(),
            },
          );
        }

        transaction.update(propertyRef, {
          coverMediaId: replacement?.id || '',

          updatedAt:
            FieldValue.serverTimestamp(),
        });
      } else {
        // Serialize with concurrent cover changes.

        transaction.update(propertyRef, {
          updatedAt:
            FieldValue.serverTimestamp(),
        });
      }

      transaction.create(taskRef, {
        taskId,

        propertyId,

        mediaId,

        ownerId,

        mediaType: media.type,

        objectKey: storage.objectKey,

        versionId: storage.versionId,

        reservedBytes: storage.reservedBytes,

        status: 'pending',

        attempts: 0,

        quotaReleased: false,

        notBefore: Timestamp.now(),

        leaseExpiresAt: null,

        claimId: null,

        lastError: '',

        createdAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        propertyId,

        mediaId,

        taskId,

        status: 'deleting',

        alreadyRequested: false,

        replacementCoverId:
          replacement?.id || null,
      };
    },
  );
}

module.exports = {
  validateDeletionStorage,

  selectReplacementCover,

  requestMediaDeletion,
};