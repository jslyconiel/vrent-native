const {
  PutObjectCommand,
  GetObjectCommand,
  HeadObjectCommand,
  DeleteObjectCommand,
  ListObjectsV2Command,
} = require('@aws-sdk/client-s3');

const {
  getSignedUrl,
} = require('@aws-sdk/s3-request-presigner');

const {
  randomUUID,
} = require('node:crypto');

const {
  storage,
  bucket,
} = require('../config/storage.cjs');

const {
  UPLOAD_POLICY,
} = require('../config/upload-policy.cjs');

// ==========================================
// CREATE STORAGE OBJECT KEY
// ==========================================

function createObjectKey({
  ownerId,
  propertyId,
  mediaType,
  extension,
}) {
  const mediaId = randomUUID();

  const safeOwnerId =
    encodeURIComponent(ownerId);

  const objectKey =
    `properties/${safeOwnerId}/` +
    `${propertyId}/${mediaType}/` +
    `${mediaId}.${extension}`;

  return {
    mediaId,
    objectKey,
  };
}

// ==========================================
// CREATE SIGNED UPLOAD URL
// ==========================================

async function createUploadUrl({
  objectKey,
  contentType,
  fileSize,
  expiresIn = UPLOAD_POLICY.urlSeconds,
}) {
  if (!UPLOAD_POLICY.enabled) {
    throw new Error(
      'Media upload issuance is disabled.'
    );
  }

  if (
    typeof objectKey !== 'string' ||
    !objectKey.startsWith('properties/')
  ) {
    throw new Error(
      'Invalid storage object key.'
    );
  }

  if (
    typeof contentType !== 'string' ||
    !contentType
  ) {
    throw new Error(
      'Invalid content type.'
    );
  }

  if (
    !Number.isSafeInteger(fileSize) ||
    fileSize <= 0
  ) {
    throw new Error(
      'Invalid upload file size.'
    );
  }

  if (
    !Number.isSafeInteger(expiresIn) ||
    expiresIn <= 0 ||
    expiresIn > UPLOAD_POLICY.urlSeconds
  ) {
    throw new Error(
      'Invalid signed URL expiration.'
    );
  }

  const command = new PutObjectCommand({
    Bucket: bucket,

    Key: objectKey,

    ContentType: contentType,

    ContentLength: fileSize,
  });

  const url = await getSignedUrl(
    storage,
    command,
    {
      expiresIn,

      signableHeaders: new Set([
        'content-type',
        'content-length',
      ]),
    }
  );

  return {
    url,

    method: 'PUT',

    headers: {
      'Content-Type': contentType,
    },

    contentLength: fileSize,

    expiresIn,
  };
}

// ==========================================
// CREATE SIGNED READ URL
// ==========================================

async function createReadUrl(objectKey) {
  if (
    typeof objectKey !== 'string' ||
    !objectKey.startsWith('properties/')
  ) {
    throw new Error(
      'Invalid storage object key.'
    );
  }

  const command = new GetObjectCommand({
    Bucket: bucket,

    Key: objectKey,
  });

  return getSignedUrl(
    storage,
    command,
    {
      expiresIn:
        UPLOAD_POLICY.readUrlSeconds,
    }
  );
}

// ==========================================
// INSPECT STORED OBJECT
// ==========================================

async function inspectObject(objectKey) {
  const command = new HeadObjectCommand({
    Bucket: bucket,

    Key: objectKey,
  });

  const result = await storage.send(command);

  return {
    contentType:
      result.ContentType || '',

    fileSize:
      result.ContentLength ?? 0,

    eTag:
      result.ETag || '',

    versionId:
      result.VersionId || null,

    lastModified:
      result.LastModified || null,
  };
}

// ==========================================
// DELETE STORED OBJECT
// ==========================================

async function deleteObject(
  objectKey,
  versionId = null
) {
  const command = new DeleteObjectCommand({
    Bucket: bucket,

    Key: objectKey,

    ...(versionId
      ? { VersionId: versionId }
      : {}),
  });

  return storage.send(command);
}

// ==========================================
// VERIFY BACKBLAZE CONNECTION
// ==========================================

async function checkStorageConnection() {
  console.log('');
  console.log('Checking Backblaze B2...');

  console.log(
    'Bucket:',
    bucket
  );

  console.log(
    'Endpoint:',
    process.env.B2_ENDPOINT
  );

  console.log(
    'Region:',
    process.env.B2_REGION
  );

  try {
    await storage.send(
      new ListObjectsV2Command({
        Bucket: bucket,

        MaxKeys: 1,
      })
    );

    console.log(
      '[OK] Bucket access verified.'
    );

    return true;
  } catch (error) {
    console.error('');
    console.error(
      '========== STORAGE ERROR =========='
    );

    console.error(
      'Error name:',
      error.name
    );

    console.error(
      'Error code:',
      error.Code || error.code || 'Unknown'
    );

    console.error(
      'Message:',
      error.message
    );

    console.error(
      'HTTP status:',
      error.$metadata?.httpStatusCode
    );

    console.error(
      'Request ID:',
      error.$metadata?.requestId
    );

    console.error(
      'Attempts:',
      error.$metadata?.attempts
    );

    console.error(
      '==================================='
    );

    throw error;
  }
}

module.exports = {
  createObjectKey,
  createUploadUrl,
  createReadUrl,
  inspectObject,
  deleteObject,
  checkStorageConnection,
};