const { VIDEO_POLICY } = require('../config/video-policy.cjs');
const { checkVideoDependencies } = require('./ffmpeg-service.cjs');

// Keep photo uploads available when optional video tools are not installed.
// Cache probes briefly so listing refreshes do not spawn repeated processes.
function createVideoAvailabilityService({ policy, checkDependencies, now = Date.now }) {
  let cached = null;
  let checkedAt = 0;
  let pending = null;

  async function getStatus() {
    if (!policy.enabled) {
      return {
        enabled: false,
        checked: false,
        reason: 'Video uploads are disabled on the media server.',
      };
    }
    if (cached && now() - checkedAt < 30000) return cached;
    if (pending) return pending;
    pending = (async () => {
      try {
        await checkDependencies();
        cached = { enabled: true, checked: true, reason: null };
      } catch (_) {
        cached = {
          enabled: false,
          checked: true,
          reason: 'Video processing requires FFmpeg and ffprobe on the media server.',
        };
      }
      checkedAt = now();
      return cached;
    })();
    try {
      return await pending;
    } finally {
      pending = null;
    }
  }

  return { getStatus };
}

const videoAvailability = createVideoAvailabilityService({
  policy: VIDEO_POLICY,
  checkDependencies: checkVideoDependencies,
});

module.exports = { createVideoAvailabilityService, videoAvailability };
