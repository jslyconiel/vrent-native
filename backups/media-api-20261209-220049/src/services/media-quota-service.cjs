const {
  MEDIA_LIMITS,
  MEDIA_CONFIG,
} = require('../config/media.cjs');

// ==========================================
// MEDIA QUOTA ERROR
// ==========================================

class MediaQuotaError extends Error {
  constructor(message, code = 'MEDIA_QUOTA_ERROR') {
    super(message);

    this.name = 'MediaQuotaError';

    this.code = code;

    this.statusCode = 409;
  }
}

// ==========================================
// EMPTY QUOTA
// ==========================================

function emptyQuota(propertyId, ownerId) {
  return {
    propertyId,
    ownerId,

    images: 0,
    videos: 0,
    panoramas: 0,

    pendingUploads: 0,

    totalBytes: 0,
  };
}

// ==========================================
// QUOTA FIELD
// ==========================================

function quotaField(mediaType) {
  switch (mediaType) {
    case 'image':
      return 'images';

    case 'video':
      return 'videos';

    case 'panorama':
      return 'panoramas';

    default:
      throw new MediaQuotaError(
        'Unsupported media type.',
        'INVALID_MEDIA_TYPE'
      );
  }
}

// ==========================================
// QUOTA VALIDATION
// ==========================================

function normalizeQuota(
  data,
  propertyId,
  ownerId
) {
  if (!data) {
    return emptyQuota(
      propertyId,
      ownerId
    );
  }

  if (
    data.propertyId !== propertyId ||
    data.ownerId !== ownerId
  ) {
    throw new MediaQuotaError(
      'Media quota ownership mismatch.',
      'QUOTA_OWNERSHIP_MISMATCH'
    );
  }

  const fields = [
    'images',
    'videos',
    'panoramas',
    'pendingUploads',
    'totalBytes',
  ];

  for (const field of fields) {
    if (
      !Number.isSafeInteger(data[field]) ||
      data[field] < 0
    ) {
      throw new MediaQuotaError(
        `Invalid quota field: ${field}`,
        'INVALID_QUOTA_STATE'
      );
    }
  }

  return {
    propertyId,
    ownerId,

    images: data.images,

    videos: data.videos,

    panoramas: data.panoramas,

    pendingUploads: data.pendingUploads,

    totalBytes: data.totalBytes,
  };
}

// ==========================================
// RESERVE MEDIA QUOTA
// ==========================================

function reserveQuota(
  quota,
  mediaType,
  fileSize
) {
  const field = quotaField(mediaType);

  const limit = MEDIA_LIMITS[mediaType];

  if (
    !Number.isSafeInteger(fileSize) ||
    fileSize <= 0 ||
    fileSize > limit.maximumBytes
  ) {
    throw new MediaQuotaError(
      'Invalid media file size.',
      'INVALID_FILE_SIZE'
    );
  }

  if (quota[field] >= limit.maximumItems) {
    throw new MediaQuotaError(
      `Maximum ${limit.maximumItems} ${mediaType} items allowed.`,
      'MEDIA_ITEM_LIMIT'
    );
  }

  if (
    quota.pendingUploads >=
    MEDIA_CONFIG.maximumPendingUploads
  ) {
    throw new MediaQuotaError(
      'Too many pending uploads. Complete existing uploads first.',
      'PENDING_UPLOAD_LIMIT'
    );
  }

  if (
    quota.totalBytes + fileSize >
    MEDIA_CONFIG.maximumPropertyBytes
  ) {
    throw new MediaQuotaError(
      'Property storage limit exceeded.',
      'PROPERTY_STORAGE_LIMIT'
    );
  }

  return {
    ...quota,

    [field]: quota[field] + 1,

    pendingUploads:
      quota.pendingUploads + 1,

    totalBytes:
      quota.totalBytes + fileSize,
  };
}

// ==========================================
// COMPLETE MEDIA QUOTA
// ==========================================

function completeQuota(quota) {
  if (quota.pendingUploads <= 0) {
    throw new MediaQuotaError(
      'No pending upload reservation.',
      'INVALID_QUOTA_STATE'
    );
  }

  return {
    ...quota,

    pendingUploads:
      quota.pendingUploads - 1,
  };
}

// ==========================================
// RELEASE MEDIA QUOTA
// ==========================================

function releaseQuota(
  quota,
  mediaType,
  fileSize,
  wasPending = true
) {
  const field = quotaField(mediaType);

  if (
    !Number.isSafeInteger(fileSize) ||
    fileSize <= 0 ||
    quota[field] <= 0 ||
    quota.totalBytes < fileSize ||
    (wasPending && quota.pendingUploads <= 0)
  ) {
    throw new MediaQuotaError(
      'Invalid media quota release.',
      'INVALID_QUOTA_STATE'
    );
  }

  return {
    ...quota,

    [field]: quota[field] - 1,

    pendingUploads: wasPending
      ? quota.pendingUploads - 1
      : quota.pendingUploads,

    totalBytes:
      quota.totalBytes - fileSize,
  };
}

// ==========================================
// QUOTA SUMMARY
// ==========================================

function quotaSummary(quota) {
  return {
    images: {
      used: quota.images,

      maximum:
        MEDIA_LIMITS.image.maximumItems,

      remaining: Math.max(
        0,
        MEDIA_LIMITS.image.maximumItems -
          quota.images
      ),
    },

    videos: {
      used: quota.videos,

      maximum:
        MEDIA_LIMITS.video.maximumItems,

      remaining: Math.max(
        0,
        MEDIA_LIMITS.video.maximumItems -
          quota.videos
      ),
    },

    panoramas: {
      used: quota.panoramas,

      maximum:
        MEDIA_LIMITS.panorama.maximumItems,

      remaining: Math.max(
        0,
        MEDIA_LIMITS.panorama.maximumItems -
          quota.panoramas
      ),
    },

    storage: {
      usedBytes: quota.totalBytes,

      maximumBytes:
        MEDIA_CONFIG.maximumPropertyBytes,

      remainingBytes: Math.max(
        0,
        MEDIA_CONFIG.maximumPropertyBytes -
          quota.totalBytes
      ),
    },

    pendingUploads:
      quota.pendingUploads,
  };
}

module.exports = {
  MediaQuotaError,
  emptyQuota,
  quotaField,
  normalizeQuota,
  reserveQuota,
  completeQuota,
  releaseQuota,
  quotaSummary,
};