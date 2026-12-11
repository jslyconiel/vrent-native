const MB = 1024 * 1024;

const MEDIA_LIMITS = Object.freeze({
  image: Object.freeze({
    maximumItems: 15,
    maximumBytes: 10 * MB,
  }),

  video: Object.freeze({
    maximumItems: 2,
    maximumBytes: 100 * MB,
  }),

  panorama: Object.freeze({
    maximumItems: 8,
    maximumBytes: 20 * MB,
  }),
});

const MEDIA_CONFIG = Object.freeze({
  propertiesCollection: 'rooms',

  mediaCollection: 'media',

  sessionsCollection: 'media_upload_sessions',

  quotasCollection: 'media_quotas',

  cleanupCollection: 'media_cleanup_queue',

  uploadSessionSeconds: 900,

  readUrlSeconds: 900,

  maximumPropertyBytes: 510 * MB,

  maximumPendingUploads: 5,

  maximumFileNameLength: 180,

  maximumCaptionLength: 500,
});

module.exports = {
  MEDIA_LIMITS,
  MEDIA_CONFIG,
};