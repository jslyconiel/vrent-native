const {
  GetObjectCommand,
  PutObjectCommand,
  DeleteObjectCommand,
} = require('@aws-sdk/client-s3');

const {
  storage,
  bucket,
} = require('../config/storage.cjs');

const {
  randomUUID,
} = require('node:crypto');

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
  const response = await storage.send(
    new GetObjectCommand({
      Bucket: bucket,
      Key: objectKey,
    })
  );

  if (!response.Body) {
    throw new FileVerificationError(
      'Uploaded file is unavailable.',
      'FILE_NOT_FOUND'
    );
  }

  const chunks = [];

  let totalBytes = 0;

  try {
    for await (const chunk of response.Body) {
      const bytes = Buffer.from(chunk);

      totalBytes += bytes.length;

      if (totalBytes > maximumBytes) {
        throw new FileVerificationError(
          'Downloaded file exceeds the size limit.',
          'FILE_TOO_LARGE'
        );
      }

      chunks.push(bytes);
    }
  } finally {
    response.Body.destroy?.();
  }

  return {
    buffer: Buffer.concat(
      chunks,
      totalBytes
    ),

    contentType:
      response.ContentType || '',

    versionId:
      response.VersionId || null,

    eTag:
      response.ETag || '',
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

async function storeFinalizedFile({
  objectKey,
  buffer,
  contentType,
}) {
  const result = await storage.send(
    new PutObjectCommand({
      Bucket: bucket,

      Key: objectKey,

      Body: buffer,

      ContentType: contentType,

      ContentLength: buffer.length,

      CacheControl:
        'private, max-age=300',
    })
  );

  return {
    objectKey,

    fileSize: buffer.length,

    versionId:
      result.VersionId || null,

    eTag:
      result.ETag || '',
  };
}

// ==========================================
// DELETE EXACT FINALIZED VERSION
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

  return storage.send(
    new DeleteObjectCommand({
      Bucket: bucket,

      Key: objectKey,

      VersionId: versionId,
    })
  );
}

module.exports = {
  downloadUploadedFile,
  createFinalizedObjectKey,
  storeFinalizedFile,
  deleteFinalizedFile,
};