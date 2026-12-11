const requestedEnabled =
  process.env.MEDIA_DELETION_ENABLED === 'true';

// Do not enable this until the dedicated
// development bucket integration is verified.

const deletionPipelineReady = false;

const DELETION_POLICY = Object.freeze({
  enabled:
    requestedEnabled &&
    deletionPipelineReady,

  requestedEnabled,

  pipelineReady:
    deletionPipelineReady,
});

module.exports = {
  DELETION_POLICY,
};