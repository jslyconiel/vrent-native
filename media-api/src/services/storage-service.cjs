const {
  randomUUID,
} = require('node:crypto');

const {
  getStorageConfig,
  extensionOf,
  toPublicId,
  resourceTypeOf,
} = require('../config/storage.cjs');

const {
  UPLOAD_POLICY,
} = require('../config/upload-policy.cjs');

// ==========================================
// OBJECT KEY VALIDATION
// ==========================================

function assertObjectKey(objectKey) {
  if (
    typeof objectKey !== 'string' ||
    !objectKey.startsWith('properties/') ||
    objectKey.endsWith('/')
  ) {
    throw new Error(
      'Invalid storage object key.'
    );
  }
}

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
// CREATE SIGNED UPLOAD AUTHORIZATION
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

  assertObjectKey(objectKey);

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

  const {
    cloudinary,
    cloudName,
    apiKey,
    apiSecret,
    assetType,
  } = getStorageConfig();

  const timestamp = Math.floor(
    Date.now() / 1000
  );

  const publicId = toPublicId(objectKey);

  // Every signed value is emitted as a string
  // so the client can forward it unchanged.
  const signedParameters = {
    public_id: publicId,
    timestamp: String(timestamp),
    type: assetType,
  };

  const signature =
    cloudinary.utils.api_sign_request(
      signedParameters,
      apiSecret
    );

  return {
    url:
      `https://api.cloudinary.com/v1_1/` +
      `${cloudName}/auto/upload`,

    method: 'POST',

    headers: {},

    fields: {
      ...signedParameters,
      api_key: apiKey,
      signature,
    },

    contentLength: fileSize,

    expiresIn,
  };
}

// ==========================================
// CREATE SIGNED READ URL
// ==========================================

async function createReadUrl(
  objectKey,
  versionId = null
) {
  assertObjectKey(objectKey);

  const {
    cloudinary,
    assetType,
  } = getStorageConfig();

  const publicId = toPublicId(objectKey);

  const extension = extensionOf(objectKey);

  const version = Number(versionId);

  const options = {
    resource_type: resourceTypeOf(objectKey),

    type: assetType,

    sign_url: true,

    secure: true,
  };

  if (extension) {
    options.format = extension;
  }

  if (
    Number.isSafeInteger(version) &&
    version > 0
  ) {
    options.version = version;
  }

  return cloudinary.url(publicId, options);
}

// ==========================================
// INSPECT STORED OBJECT
// ==========================================

async function inspectObject(objectKey) {
  assertObjectKey(objectKey);

  const { cloudinary, assetType } =
    getStorageConfig();

  const resource =
    await cloudinary.api.resource(
      toPublicId(objectKey),
      {
        resource_type:
          resourceTypeOf(objectKey),

        type: assetType,
      }
    );

  return {
    contentType: '',

    fileSize: resource.bytes ?? 0,

    eTag: resource.etag || '',

    versionId:
      resource.version != null
        ? String(resource.version)
        : null,

    lastModified:
      resource.created_at || null,
  };
}

// ==========================================
// DELETE STORED OBJECT
// ==========================================

async function deleteObject(
  objectKey,
  versionId = null
) {
  assertObjectKey(objectKey);

  const { cloudinary, assetType } =
    getStorageConfig();

  try {
    const result =
      await cloudinary.uploader.destroy(
        toPublicId(objectKey),
        {
          resource_type:
            resourceTypeOf(objectKey),

          type: assetType,

          invalidate: true,
        }
      );

    // Cloudinary reports a missing asset
    // instead of throwing.
    if (result?.result === 'not found') {
      return {
        ...result,
        alreadyDeleted: true,
      };
    }

    return result;
  } catch (error) {
    if (
      error?.http_code === 404 ||
      error?.error?.http_code === 404
    ) {
      return {
        result: 'not found',
        alreadyDeleted: true,
      };
    }

    throw error;
  }
}

// ==========================================
// VERIFY CLOUDINARY CONNECTION
// ==========================================

async function checkStorageConnection() {
  const { cloudinary, cloudName } =
    getStorageConfig();

  console.log('');
  console.log('Checking Cloudinary...');

  console.log('Cloud name:', cloudName);

  try {
    await cloudinary.api.ping();

    console.log(
      '[OK] Cloudinary access verified.'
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
      'HTTP status:',
      error.http_code ||
        error.error?.http_code
    );

    console.error(
      'Message:',
      error.message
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
