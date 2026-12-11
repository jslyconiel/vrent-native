const {
  DELETION_POLICY,
} = require('../config/deletion-policy.cjs');

const {
  processDeletionQueue,
} = require('./media-deletion-queue-service.cjs');

const INTERVAL_MS = 5 * 60 * 1000;

let timer = null;

let running = false;

// ========================================
// RUN DELETION CYCLE
// ========================================

async function runDeletionCycle() {
  if (
    !DELETION_POLICY.enabled ||
    running
  ) {
    return null;
  }

  running = true;

  try {
    const result =
      await processDeletionQueue();

    if (result.scanned > 0) {
      console.log(
        '[Media deletion worker]',
        result,
      );
    }

    return result;
  } catch (error) {
    console.error(
      '[Media deletion worker]',
      error.name,
      error.code || '',
    );

    return null;
  } finally {
    running = false;
  }
}

// ========================================
// START WORKER
// ========================================

function startDeletionWorker() {
  if (!DELETION_POLICY.enabled) {
    console.log(
      '[Media deletion worker] Disabled.',
    );

    return;
  }

  if (timer) {
    return;
  }

  console.log(
    '[Media deletion worker] Started.',
  );

  void runDeletionCycle();

  timer = setInterval(
    () => {
      void runDeletionCycle();
    },

    INTERVAL_MS,
  );

  timer.unref();
}

// ========================================
// STOP WORKER
// ========================================

function stopDeletionWorker() {
  if (!timer) {
    return;
  }

  clearInterval(timer);

  timer = null;
}

module.exports = {
  runDeletionCycle,

  startDeletionWorker,

  stopDeletionWorker,
};