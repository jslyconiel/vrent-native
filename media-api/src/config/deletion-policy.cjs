const requestedEnabled =
  process.env.MEDIA_DELETION_ENABLED === 'true';

const deletionPipelineReady = true;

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