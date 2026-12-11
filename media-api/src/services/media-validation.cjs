const MB = 1024 * 1024;

const MEDIA_TYPES = {
  image: {
    maximumBytes: 10 * MB,
    mimeTypes: {
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
    },
  },

  video: {
    maximumBytes: 100 * MB,
    mimeTypes: {
      'video/mp4': 'mp4',
      'video/webm': 'webm',
    },
  },

  panorama: {
    maximumBytes: 20 * MB,
    mimeTypes: {
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
    },
  },
};

function validateMedia({
  mediaType,
  contentType,
  fileSize,
}) {
  if (
    typeof mediaType !== 'string'
    || !Object.hasOwn(
      MEDIA_TYPES,
      mediaType
    )
  ) {
    throw new Error(
      'Unsupported media category.'
    );
  }

  const config = MEDIA_TYPES[mediaType];

  if (
    typeof contentType !== 'string'
    || !Object.hasOwn(
      config.mimeTypes,
      contentType
    )
  ) {
    throw new Error(
      'Unsupported file format.'
    );
  }

  if (
    !Number.isSafeInteger(fileSize)
    || fileSize <= 0
  ) {
    throw new Error(
      'Invalid file size.'
    );
  }

  if (fileSize > config.maximumBytes) {
    throw new Error(
      'File exceeds the permitted size.'
    );
  }

  return {
    extension:
      config.mimeTypes[contentType],

    maximumBytes:
      config.maximumBytes,
  };
}

function validPropertyId(value) {
  return (
    typeof value === 'string'
    && /^[A-Za-z0-9_-]{1,128}$/.test(value)
  );
}

module.exports = {
  validateMedia,
  validPropertyId,
};