const {
  randomUUID,
} = require('node:crypto');

const {
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');

const {
  DeleteObjectCommand,
} = require('@aws-sdk/client-s3');

const {
  db,
} = require('../config/firebase.cjs');

const {
  storage,
  bucket,
} = require('../config/storage.cjs');

const {
  normalizeQuota,
  releaseQuota,
} = require('./media-quota-service.cjs');

const {
  validateDeletionStorage,
} = require('./media-deletion-service.cjs');

const QUEUE = 'media_deletion_queue';

const MAX_ATTEMPTS = 10;

const LEASE_MS = 10 * 60 * 1000;

// ========================================
// VALIDATE TASK AGAINST MEDIA
// ========================================

function validateTaskMedia(task, media) {
  if (
    !media ||
    media.status !== 'deleting' ||
    media.ownerId !== task.ownerId ||
    media.propertyId !== task.propertyId ||
    media.deletionTaskId !== task.taskId ||
    media.type !== task.mediaType
  ) {
    throw new Error(
      'Deletion task does not match media.',
    );
  }

  const validated = validateDeletionStorage({
    media,

    ownerId: task.ownerId,

    propertyId: task.propertyId,

    mediaId: task.mediaId,
  });

  if (
    validated.objectKey !== task.objectKey ||
    validated.versionId !== task.versionId ||
    validated.reservedBytes !== task.reservedBytes
  ) {
    throw new Error(
      'Deletion storage reference mismatch.',
    );
  }
}

// ========================================
// CLAIM DELETION TASK
// ========================================

async function claimDeletionTask(taskId) {
  const taskRef = db
    .collection(QUEUE)
    .doc(taskId);

  const claimId = randomUUID();

  return db.runTransaction(
    async (transaction) => {
      const snapshot =
        await transaction.get(taskRef);

      if (!snapshot.exists) {
        return null;
      }

      const task = snapshot.data();

      const now = Date.now();

      const pending =
        task.status === 'pending' &&
        task.notBefore?.toMillis() <= now;

      const expiredLease =
        task.status === 'processing' &&
        task.leaseExpiresAt?.toMillis() <= now;

      if (!pending && !expiredLease) {
        return null;
      }

      if (
        task.taskId !== taskId ||
        task.quotaReleased !== false
      ) {
        return null;
      }

      if (task.attempts >= MAX_ATTEMPTS) {
        transaction.update(taskRef, {
          status: 'failed',

          lastError:
            'Maximum deletion attempts reached.',

          leaseExpiresAt: null,

          claimId: null,

          updatedAt:
            FieldValue.serverTimestamp(),
        });

        return null;
      }

      const propertyRef = db
        .collection('rooms')
        .doc(task.propertyId);

      const mediaRef = propertyRef
        .collection('media')
        .doc(task.mediaId);

      const propertySnapshot =
        await transaction.get(propertyRef);

      const mediaSnapshot =
        await transaction.get(mediaRef);

      const property =
        propertySnapshot.data();

      const media = mediaSnapshot.data();

      if (
        !property ||
        property.ownerId !== task.ownerId
      ) {
        throw new Error(
          'Deletion property ownership mismatch.',
        );
      }

      validateTaskMedia(task, media);

      transaction.update(taskRef, {
        status: 'processing',

        claimId,

        attempts: task.attempts + 1,

        leaseExpiresAt:
          Timestamp.fromMillis(now + LEASE_MS),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return {
        ...task,

        claimId,

        attempts: task.attempts + 1,
      };
    },
  );
}

// ========================================
// DELETE EXACT STORAGE VERSION
// ========================================

async function removeStorageVersion(task) {
  if (
    !task.objectKey ||
    !task.versionId
  ) {
    throw new Error(
      'Storage key and version are required.',
    );
  }

  try {
    await storage.send(
      new DeleteObjectCommand({
        Bucket: bucket,

        Key: task.objectKey,

        VersionId: task.versionId,
      }),
      {
        abortSignal:
          AbortSignal.timeout(60_000),
      },
    );
  } catch (error) {
    // A previously removed exact version
    // is treated as an idempotent success.

    if (
      error.name === 'NoSuchVersion' ||
      error.name === 'NoSuchKey' ||
      error.Code === 'NoSuchVersion' ||
      error.Code === 'NoSuchKey'
    ) {
      return;
    }

    throw error;
  }
}

// ========================================
// FINALIZE DELETION
// ========================================

async function finalizeDeletion(task) {
  const taskRef = db
    .collection(QUEUE)
    .doc(task.taskId);

  const propertyRef = db
    .collection('rooms')
    .doc(task.propertyId);

  const mediaRef = propertyRef
    .collection('media')
    .doc(task.mediaId);

  const quotaRef = db
    .collection('media_quotas')
    .doc(task.propertyId);

  return db.runTransaction(
    async (transaction) => {
      const taskSnapshot =
        await transaction.get(taskRef);

      const propertySnapshot =
        await transaction.get(propertyRef);

      const mediaSnapshot =
        await transaction.get(mediaRef);

      const quotaSnapshot =
        await transaction.get(quotaRef);

      const currentTask =
        taskSnapshot.data();

      if (!currentTask) {
        return false;
      }

      if (
        currentTask.status === 'completed' &&
        currentTask.quotaReleased === true
      ) {
        return true;
      }

      if (
        currentTask.status !== 'processing' ||
        currentTask.claimId !== task.claimId ||
        currentTask.quotaReleased !== false
      ) {
        return false;
      }

      const property =
        propertySnapshot.data();

      const media = mediaSnapshot.data();

      if (
        !property ||
        property.ownerId !== task.ownerId
      ) {
        throw new Error(
          'Property ownership changed.',
        );
      }

      validateTaskMedia(currentTask, media);

      if (!quotaSnapshot.exists) {
        throw new Error(
          'Storage quota record is missing.',
        );
      }

      const quota = normalizeQuota(
        quotaSnapshot.data(),

        task.propertyId,

        task.ownerId,
      );

      const updatedQuota = releaseQuota(
        quota,

        currentTask.mediaType,

        currentTask.reservedBytes,

        false,
      );

      transaction.set(quotaRef, {
        ...updatedQuota,

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      // Keep a tombstone for audit and
      // idempotency purposes.

      transaction.update(mediaRef, {
        status: 'deleted',

        isCover: false,

        objectKey: '',

        storageVersionId: null,

        thumbnailObjectKey: '',

        reservedBytes: 0,

        fileSize: 0,

        errorMessage: '',

        deletedAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      transaction.update(taskRef, {
        status: 'completed',

        quotaReleased: true,

        claimId: null,

        leaseExpiresAt: null,

        lastError: '',

        completedAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return true;
    },
  );
}

// ========================================
// HANDLE FAILED DELETION
// ========================================

async function recordDeletionFailure(
  task,
  error,
) {
  const taskRef = db
    .collection(QUEUE)
    .doc(task.taskId);

  return db.runTransaction(
    async (transaction) => {
      const snapshot =
        await transaction.get(taskRef);

      const current = snapshot.data();

      if (
        !current ||
        current.status !== 'processing' ||
        current.claimId !== task.claimId
      ) {
        return;
      }

      const exhausted =
        current.attempts >= MAX_ATTEMPTS;

      const retryDelay = Math.min(
        60 * 60 * 1000,

        60_000 * Math.pow(
          2,
          current.attempts,
        ),
      );

      // Store a sanitized error identifier.
      // Do not store signed URLs or credentials.

      const errorCode = String(
        error.code ||
        error.name ||
        'DELETION_ERROR',
      ).slice(0, 100);

      transaction.update(taskRef, {
        status: exhausted
          ? 'failed'
          : 'pending',

        claimId: null,

        leaseExpiresAt: null,

        notBefore: Timestamp.fromMillis(
          Date.now() + retryDelay,
        ),

        lastError: errorCode,

        updatedAt:
          FieldValue.serverTimestamp(),
      });
    },
  );
}

// ========================================
// PROCESS SINGLE TASK
// ========================================

async function processDeletionTask(taskId) {
  const task =
    await claimDeletionTask(taskId);

  if (!task) {
    return false;
  }

  try {
    await removeStorageVersion(task);

    return await finalizeDeletion(task);
  } catch (error) {
    await recordDeletionFailure(
      task,
      error,
    );

    return false;
  }
}

// ========================================
// PROCESS DELETION QUEUE
// ========================================

async function processDeletionQueue() {
  const now = Timestamp.now();

  const queue = db.collection(QUEUE);

  const pending = await queue
    .where('status', '==', 'pending')
    .where('notBefore', '<=', now)
    .limit(25)
    .get();

  const expired = await queue
    .where('status', '==', 'processing')
    .where('leaseExpiresAt', '<=', now)
    .limit(25)
    .get();

  const taskIds = new Set([
    ...pending.docs.map(
      (document) => document.id,
    ),

    ...expired.docs.map(
      (document) => document.id,
    ),
  ]);

  let completed = 0;

  let unsuccessful = 0;

  for (const taskId of taskIds) {
    try {
      const result =
        await processDeletionTask(taskId);

      if (result) {
        completed++;
      } else {
        unsuccessful++;
      }
    } catch (error) {
      unsuccessful++;

      console.error(
        '[Media deletion]',
        taskId,
        error.name,
        error.code || '',
      );
    }
  }

  return {
    scanned: taskIds.size,

    completed,

    unsuccessful,
  };
}

module.exports = {
  claimDeletionTask,

  processDeletionTask,

  processDeletionQueue,
};