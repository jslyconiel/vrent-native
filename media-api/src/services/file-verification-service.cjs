const sharp = require('sharp');
const {
  createHash,
} = require('node:crypto');
const {
  verifyAndProcessVideo,
} = require('./video-verification-service.cjs');

const {
  MEDIA_LIMITS,
} = require('../config/media.cjs');

class FileVerificationError extends Error {
  constructor(
    message,
    code = 'FILE_VERIFICATION_FAILED'
  ) {
    super(message);

    this.name = 'FileVerificationError';
    this.code = code;
    this.statusCode = 422;
  }
}

// ==========================================
// SUPPORTED CONTENT TYPES
// ==========================================

const SUPPORTED_TYPES = {
  image: [
    'image/jpeg',
    'image/png',
    'image/webp',
  ],

  panorama: [
    'image/jpeg',
    'image/png',
    'image/webp',
  ],

  video: [
    'video/mp4',
    'video/webm',
  ],
};

// ==========================================
// VERIFY BINARY FILE CONTENT
// ==========================================

async function verifyFile({
  buffer,
  mediaType,
  contentType,
  expectedSize,
}) {
  if (
    !Object.hasOwn(
      SUPPORTED_TYPES,
      mediaType
    )
  ) {
    throw new FileVerificationError(
      'Unsupported media type.',
      'INVALID_MEDIA_TYPE'
    );
  }

  if (
    !Buffer.isBuffer(buffer) ||
    buffer.length === 0
  ) {
    throw new FileVerificationError(
      'The uploaded file is empty.',
      'EMPTY_FILE'
    );
  }

  if (
    buffer.length !== expectedSize
  ) {
    throw new FileVerificationError(
      'Uploaded file size does not match.',
      'FILE_SIZE_MISMATCH'
    );
  }

  if (
    buffer.length >
    MEDIA_LIMITS[mediaType].maximumBytes
  ) {
    throw new FileVerificationError(
      'Uploaded file exceeds the size limit.',
      'FILE_TOO_LARGE'
    );
  }

  const {
    fileTypeFromBuffer,
  } = await import('file-type');

  let detected;

  try {
    detected =
      await fileTypeFromBuffer(buffer);
  } catch {
    throw new FileVerificationError(
      'Unable to identify the file format.',
      'INVALID_FILE_CONTENT'
    );
  }

  if (!detected) {
    throw new FileVerificationError(
      'Unrecognized file format.',
      'UNKNOWN_FILE_FORMAT'
    );
  }

  if (
    !SUPPORTED_TYPES[mediaType]
      .includes(detected.mime)
  ) {
    throw new FileVerificationError(
      'The actual file format is unsupported.',
      'UNSUPPORTED_FILE_FORMAT'
    );
  }

  if (detected.mime !== contentType) {
    throw new FileVerificationError(
      'Declared content type does not match the file.',
      'CONTENT_TYPE_MISMATCH'
    );
  }

  if (mediaType === 'video') {
    const checksum = createHash('sha256')
      .update(buffer)
      .digest('hex');

    const verified =
      await verifyAndProcessVideo({
        buffer,
        expectedChecksum: checksum,
      });

    return verified;
  }

  return verifyImage({
    buffer,
    mediaType,
    detected,
  });
}

// ==========================================
// VERIFY IMAGE CONTENT
// ==========================================

async function verifyImage({
  buffer,
  mediaType,
  detected,
}) {
  let metadata;

  try {
    metadata = await sharp(buffer, {
      failOn: 'warning',
      limitInputPixels: 40000000,
    }).metadata();
  } catch {
    throw new FileVerificationError(
      'The image cannot be decoded.',
      'INVALID_IMAGE'
    );
  }

  const width = metadata.width || 0;
  const height = metadata.height || 0;

  if (
    width < 200 ||
    height < 200
  ) {
    throw new FileVerificationError(
      'Image resolution is too small.',
      'IMAGE_TOO_SMALL'
    );
  }

  if (
    width > 12000 ||
    height > 12000 ||
    width * height > 40000000
  ) {
    throw new FileVerificationError(
      'Image resolution exceeds the limit.',
      'IMAGE_TOO_LARGE'
    );
  }

  if ((metadata.pages || 1) > 1) {
    throw new FileVerificationError(
      'Animated images are not supported.',
      'ANIMATED_IMAGE'
    );
  }

  if (mediaType === 'panorama') {
    const ratio = width / height;

    if (
      ratio < 1.95 ||
      ratio > 2.05
    ) {
      throw new FileVerificationError(
        '360-degree panoramas must use a 2:1 aspect ratio.',
        'INVALID_PANORAMA_RATIO'
      );
    }

    if (
      width < 2048 ||
      height < 1024
    ) {
      throw new FileVerificationError(
        'Panorama resolution must be at least 2048 x 1024.',
        'PANORAMA_TOO_SMALL'
      );
    }
  }

  // Re-encode instead of publishing the
  // original untrusted uploaded bytes.
  // Sharp strips metadata by default.

  let output;

  try {
    output = await sharp(buffer, {
      failOn: 'warning',
      limitInputPixels: 40000000,
    })
      .rotate()
      .resize({
        width:
          mediaType === 'panorama'
            ? 8192
            : 1920,

        height:
          mediaType === 'panorama'
            ? 4096
            : 1920,

        fit: 'inside',
        withoutEnlargement: true,
      })
      .webp({
        quality: 85,
      })
      .toBuffer({
        resolveWithObject: true,
      });
  } catch {
    throw new FileVerificationError(
      'Image processing failed.',
      'IMAGE_PROCESSING_FAILED'
    );
  }

  if (
    mediaType === 'panorama' &&
    (
      output.info.width /
        output.info.height < 1.95 ||
      output.info.width /
        output.info.height > 2.05
    )
  ) {
    throw new FileVerificationError(
      'Processed panorama has an invalid aspect ratio.',
      'INVALID_PANORAMA_RATIO'
    );
  }

  if (
    output.data.length >
    MEDIA_LIMITS[mediaType].maximumBytes
  ) {
    throw new FileVerificationError(
      'Processed image exceeds the size limit.',
      'PROCESSED_FILE_TOO_LARGE'
    );
  }

  return {
    verified: true,

    originalContentType:
      detected.mime,

    contentType: 'image/webp',

    extension: 'webp',

    buffer: output.data,

    fileSize: output.data.length,

    width: output.info.width,

    height: output.info.height,

    durationSeconds: 0,
  };
}

module.exports = {
  FileVerificationError,
  verifyFile,
};