const {
  recoverExpiredSessions,
} = require('./session-recovery-service.cjs');

const {
  processCleanupQueue,
} = require('./cleanup-queue-service.cjs');

const INTERVAL_MS = 5 * 60 * 1000;

let timer = null;

let running = false;

// ==========================================
// EXECUTE CLEANUP CYCLE
// ==========================================

async function runCleanupCycle() {
  if (running) {
    return;
  }

  running = true;

  try {
    const recovered =
      await recoverExpiredSessions();

    const cleaned =
      await processCleanupQueue();

    if (recovered > 0 || cleaned > 0) {
      console.log(
        '[MEDIA CLEANUP]',
        `Recovered: ${recovered}`,
        `Cleaned: ${cleaned}`
      );
    }

    return {
      recovered,
      cleaned,
    };
  } catch (error) {
    console.error(
      '[MEDIA CLEANUP ERROR]',
      error.message
    );
  } finally {
    running = false;
  }
}

// ==========================================
// START CLEANUP WORKER
// ==========================================

function startCleanupWorker() {
  if (timer) {
    return;
  }

  if (
    process.env.MEDIA_CLEANUP_ENABLED !== 'true'
  ) {
    console.log(
      '[MEDIA CLEANUP] Worker disabled.'
    );

    return;
  }

  console.log(
    '[MEDIA CLEANUP] Worker started.'
  );

  void runCleanupCycle();

  timer = setInterval(
    () => void runCleanupCycle(),
    INTERVAL_MS
  );

  timer.unref?.();
}

// ==========================================
// STOP CLEANUP WORKER
// ==========================================

function stopCleanupWorker() {
  if (timer) {
    clearInterval(timer);

    timer = null;
  }

  console.log(
    '[MEDIA CLEANUP] Worker stopped.'
  );
}

module.exports = {
  runCleanupCycle,
  startCleanupWorker,
  stopCleanupWorker,
};