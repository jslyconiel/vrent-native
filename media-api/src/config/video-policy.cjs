
const requestedEnabled =
  process.env.MEDIA_VIDEO_ENABLED === 'true';

// Keep disabled until integration testing is complete.
const videoPipelineReady = false;

const VIDEO_POLICY = Object.freeze({
  enabled: requestedEnabled && videoPipelineReady,

  requestedEnabled,
  pipelineReady: videoPipelineReady,

  maximumVideosPerProperty: 2,

  maximumFileBytes: 100 * 1024 * 1024,

  minimumDurationSeconds: 1,
  maximumDurationSeconds: 300,

  minimumWidth: 240,
  minimumHeight: 240,

  maximumDimension: 4096,

  outputMaximumWidth: 1920,
  outputMaximumHeight: 1080,

  maximumFrameRate: 60,
  outputFrameRate: 30,

  outputContentType: 'video/mp4',
  outputExtension: 'mp4',

  probeTimeoutMilliseconds: 30000,
  processingTimeoutMilliseconds: 300000,

  ffmpegPath:
    process.env.FFMPEG_PATH || 'ffmpeg',

  ffprobePath:
    process.env.FFPROBE_PATH || 'ffprobe',
});

module.exports = {
  VIDEO_POLICY,
};
