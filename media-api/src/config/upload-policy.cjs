const uploadEnabled =
  process.env.MEDIA_UPLOAD_ENABLED === 'true';

const uploadUrlSeconds = Number(
  process.env.MEDIA_UPLOAD_URL_SECONDS || 300
);

if (
  !Number.isSafeInteger(uploadUrlSeconds) ||
  uploadUrlSeconds < 60 ||
  uploadUrlSeconds > 900
) {
  throw new Error(
    'MEDIA_UPLOAD_URL_SECONDS must be between 60 and 900.'
  );
}

const uploadPipelineReady = true;

const UPLOAD_POLICY = Object.freeze({
  enabled:
    uploadEnabled && uploadPipelineReady,

  requestedEnabled:
    uploadEnabled,

  pipelineReady:
    uploadPipelineReady,

  urlSeconds:
    uploadUrlSeconds,

  readUrlSeconds: 900,
});

module.exports = {
  UPLOAD_POLICY,
};