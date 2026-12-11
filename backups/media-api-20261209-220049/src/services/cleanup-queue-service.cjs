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
  deleteAllObjectVersions,
} = require('./storage-cleanup-service.cjs');

const MAX_ATTEMPTS = 10;

const LEASE_MS = 10 * 60 * 1000;

// ==========================================
// CLAIM CLEANUP TASK
// ==========================================

async function claimCleanupTask(taskId) {
  const taskRef = db
    .collection(MEDIA_CONFIG.cleanupCollection)
    .doc(taskId);

  const claimId = randomUUID();

  return db.runTransaction(async transaction => {
    const snapshot =
      await transaction.get(taskRef);

    if (!snapshot.exists) {
      return null;
    }

    const task = snapshot.data();

    const now = Date.now();

    const pending =
      task.status === 'pending' &&
      task.notBefore.toMillis() <= now;

    const abandoned =
      task.status === 'processing' &&
      task.leaseExpiresAt &&
      task.leaseExpiresAt.toMillis() <= now;

    if (!pending && !abandoned) {
      return null;
    }

    if (task.attempts >= MAX_ATTEMPTS) {
      transaction.update(taskRef, {
        status: 'failed',

        updatedAt:
          FieldValue.serverTimestamp(),
      });

      return null;
    }

    const sessionRef = db
      .collection(MEDIA_CONFIG.sessionsCollection)
      .doc(task.sessionId);

    const sessionSnapshot =
      await transaction.get(sessionRef);

    if (!sessionSnapshot.exists) {
      throw new Error(
        'Cleanup session is missing.'
      );
    }

    const session = sessionSnapshot.data();

    if (
      task.ownerId !== session.ownerId ||
      task.propertyId !== session.propertyId
    ) {
      throw new Error(
        'Cleanup ownership mismatch.'
      );
    }

    const temporaryAllowed =
      task.type === 'temporary_upload' &&
      task.objectKey === session.objectKey &&
      ['completed', 'expired'].includes(
        session.status
      );

    const finalizedAllowed =
      task.type === 'abandoned_finalized' &&
      task.objectKey === session.finalizedObjectKey &&
      session.status === 'expired';

    if (!temporaryAllowed && !finalizedAllowed) {
      throw new Error(
        'Cleanup target is not authorized.'
      );
    }

    const mediaRef = db
      .collection('rooms')
      .doc(session.propertyId)
      .collection('media')
      .doc(session.mediaId);

    const mediaSnapshot =
      await transaction.get(mediaRef);

    const media = mediaSnapshot.data();

    if (
      media?.status === 'ready' &&
      media.objectKey === task.objectKey
    ) {
      throw new Error(
        'Cannot delete finalized ready media.'
      );
    }

    transaction.update(taskRef, {
      status: 'processing',

      claimId,

      attempts: task.attempts + 1,

      leaseExpiresAt: Timestamp.fromMillis(
        now + LEASE_MS
      ),

      updatedAt:
        FieldValue.serverTimestamp(),
    });

    return {
      ...task,

      taskId,

      claimId,

      attempts: task.attempts + 1,
    };
  });
}

// ==========================================
// UPDATE CLEANUP RESULT
// ==========================================

async function finishCleanupTask(
  claim,
  error = null
) {
  const taskRef = db
    .collection(MEDIA_CONFIG.cleanupCollection)
    .doc(claim.taskId);

  return db.runTransaction(async transaction => {
    const snapshot =
      await transaction.get(taskRef);

    if (!snapshot.exists) {
      return false;
    }

    const task = snapshot.data();

    if (
      task.status !== 'processing' ||
      task.claimId !== claim.claimId
    ) {
      return false;
    }

    if (!error) {
      transaction.update(taskRef, {
        status: 'completed',

        completedAt:
          FieldValue.serverTimestamp(),

        updatedAt:
          FieldValue.serverTimestamp(),

        leaseExpiresAt: null,

        lastError: '',
      });

      return true;
    }

    const exhausted =
      claim.attempts >= MAX_ATTEMPTS;

    const retryDelay = Math.min(
      60 * 60 * 1000,

      60000 * Math.pow(
        2,
        claim.attempts
      )
    );

    transaction.update(taskRef, {
      status: exhausted
        ? 'failed'
        : 'pending',

      lastError: String(
        error.message || 'Cleanup failed.'
      ).slice(0, 500),

      notBefore: Timestamp.fromMillis(
        Date.now() + retryDelay
      ),

      leaseExpiresAt: null,

      updatedAt:
        FieldValue.serverTimestamp(),
    });

    return false;
  });
}

// ==========================================
// PROCESS ONE CLEANUP TASK
// ==========================================

async function processCleanupTask(taskId) {
  const claim =
    await claimCleanupTask(taskId);

  if (!claim) {
    return false;
  }

  try {
    await deleteAllObjectVersions(
      claim.objectKey
    );

    return finishCleanupTask(claim);
  } catch (error) {
    console.error(
      'Storage cleanup failed:',
      taskId,
      error.message
    );

    return finishCleanupTask(
      claim,
      error
    );
  }
}

// ==========================================
// PROCESS CLEANUP QUEUE
// ==========================================

async function processCleanupQueue() {
  const queue = db.collection(
    MEDIA_CONFIG.cleanupCollection
  );

  const now = Timestamp.now();

  const [
    pending,
    abandoned,
  ] = await Promise.all([
    queue
      .where('status', '==', 'pending')
      .where('notBefore', '<=', now)
      .limit(25)
      .get(),

    queue
      .where('status', '==', 'processing')
      .where('leaseExpiresAt', '<=', now)
      .limit(25)
      .get(),
  ]);

  let completed = 0;

  for (const document of [
    ...pending.docs,
    ...abandoned.docs,
  ]) {
    try {
      const result =
        await processCleanupTask(
          document.id
        );

      if (result) {
        completed++;
      }
    } catch (error) {
      console.error(
        'Cleanup task error:',
        document.id,
        error.message
      );
    }
  }

  return completed;
}

module.exports = {
  claimCleanupTask,
  finishCleanupTask,
  processCleanupTask,
  processCleanupQueue,
};