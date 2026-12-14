const {
  randomUUID,
} = require('node:crypto');

const {
  getStorageConfig,
  toPublicId,
} = require('../config/storage.cjs');

const {
  createReadUrl,
  deleteObject,
} = require('./storage-service.cjs');

const {
  FileVerificationError,
} = require('./file-verification-service.cjs');

// ==========================================
// DOWNLOAD UPLOADED FILE
// ==========================================

async function downloadUploadedFile({
  objectKey,
  maximumBytes,
}) {
  const url = await createReadUrl(objectKey);

  let response;

  try {
    response = await fetch(url, {
      signal: AbortSignal.timeout(120_000),
    });
  } catch (_) {
    throw new FileVerificationError(
      'Uploaded file is unavailable.',
      'FILE_NOT_FOUND'
    );
  }

  if (!response.ok || !response.body) {
    throw new FileVerificationError(
      'Uploaded file is unavailable.',
      'FILE_NOT_FOUND'
    );
  }

  const declaredLength = Number(
    response.headers.get('content-length') || 0
  );

  if (
    Number.isFinite(declaredLength) &&
    declaredLength > maximumBytes
  ) {
    throw new FileVerificationError(
      'Downloaded file exceeds the size limit.',
      'FILE_TOO_LARGE'
    );
  }

  let buffer;

  try {
    buffer = Buffer.from(
      await response.arrayBuffer()
    );
  } catch (_) {
    throw new FileVerificationError(
      'Uploaded file is unavailable.',
      'FILE_NOT_FOUND'
    );
  }

  if (buffer.length > maximumBytes) {
    throw new FileVerificationError(
      'Downloaded file exceeds the size limit.',
      'FILE_TOO_LARGE'
    );
  }

  return {
    buffer,

    contentType:
      response.headers.get('content-type') || '',

    versionId:
      response.headers.get('etag') || null,

    eTag: response.headers.get('etag') || '',
  };
}

// ==========================================
// CREATE FINALIZED OBJECT KEY
// ==========================================

function createFinalizedObjectKey({
  ownerId,
  propertyId,
  mediaId,
  extension,
}) {
  const version = randomUUID();

  return (
    `properties/${encodeURIComponent(ownerId)}/` +
    `${propertyId}/finalized/` +
    `${mediaId}/${version}.${extension}`
  );
}

// ==========================================
// STORE VERIFIED MEDIA
// ==========================================

function uploadBuffer({
  publicId,
  buffer,
  assetType,
}) {
  const { cloudinary } = getStorageConfig();

  return new Promise((resolve, reject) => {
    const stream =
      cloudinary.uploader.upload_stream(
        {
          public_id: publicId,

          resource_type: 'auto',

          type: assetType,

          overwrite: false,

          invalidate: true,
        },
        (error, result) => {
          if (error || !result) {
            reject(
              error ||
                new Error(
                  'Cloudinary upload failed.'
                )
            );

            return;
          }

          resolve(result);
        }
      );

    stream.on('error', reject);

    stream.end(buffer);
  });
}

async function storeFinalizedFile({
  objectKey,
  buffer,
  contentType,
}) {
  const { assetType } = getStorageConfig();

  const publicId = toPublicId(objectKey);

  const result = await uploadBuffer({
    publicId,
    buffer,
    assetType,
  });

  const versionId = String(
    result.version ??
      result.version_id ??
      result.etag ??
      ''
  );

  return {
    objectKey,

    fileSize: result.bytes ?? buffer.length,

    versionId: versionId || 'cloudinary',

    eTag: result.etag || '',

    contentType,
  };
}

// ==========================================
// DELETE EXACT FINALIZED OBJECT
// ==========================================

async function deleteFinalizedFile({
  objectKey,
  versionId,
}) {
  if (!versionId) {
    throw new Error(
      'Storage version ID is required.'
    );
  }

  return deleteObject(objectKey);
}

module.exports = {
  downloadUploadedFile,
  createFinalizedObjectKey,
  storeFinalizedFile,
  deleteFinalizedFile,
};
