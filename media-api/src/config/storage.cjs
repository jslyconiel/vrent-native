const {
  v2: cloudinary,
} = require('cloudinary');

// ==========================================
// CLOUDINARY CONFIGURATION
// ==========================================

const required = [
  'CLOUDINARY_CLOUD_NAME',
  'CLOUDINARY_API_KEY',
  'CLOUDINARY_API_SECRET',
];

let configured = false;

function getStorageConfig() {
  for (const key of required) {
    const value = process.env[key];

    if (
      !value ||
      value.startsWith('YOUR_')
    ) {
      throw new Error(
        `Missing storage configuration: ${key}`
      );
    }
  }

  const cloudName =
    process.env.CLOUDINARY_CLOUD_NAME;

  const apiKey =
    process.env.CLOUDINARY_API_KEY;

  const apiSecret =
    process.env.CLOUDINARY_API_SECRET;

  const assetType =
    process.env.CLOUDINARY_ASSET_TYPE ||
    'authenticated';

  // Public delivery types would bypass the
  // signed-URL privacy model.
  if (
    !['authenticated', 'private'].includes(
      assetType
    )
  ) {
    throw new Error(
      'CLOUDINARY_ASSET_TYPE must be authenticated or private.'
    );
  }

  if (!configured) {
    cloudinary.config({
      cloud_name: cloudName,
      api_key: apiKey,
      api_secret: apiSecret,
      secure: true,
    });

    configured = true;
  }

  return {
    cloudinary,

    cloudName,

    apiKey,

    apiSecret,

    // Authenticated assets are only deliverable
    // through signed URLs, matching the previous
    // private-bucket behaviour.
    assetType,

    // Optional folder prefix for the public ID.
    // The Firestore objectKey stays unchanged.
    folder: (
      process.env.CLOUDINARY_FOLDER || ''
    ).replace(/^\/+|\/+$/g, ''),
  };
}

// ==========================================
// OBJECT KEY MAPPING
// ==========================================

function extensionOf(objectKey) {
  const match = /\.([A-Za-z0-9]+)$/.exec(
    objectKey
  );

  return match
    ? match[1].toLowerCase()
    : '';
}

function toPublicId(objectKey) {
  const withoutExtension = objectKey.replace(
    /\.[A-Za-z0-9]+$/,
    ''
  );

  const { folder } = getStorageConfig();

  return folder
    ? `${folder}/${withoutExtension}`
    : withoutExtension;
}

function resourceTypeOf(objectKey) {
  const extension = extensionOf(objectKey);

  if (
    [
      'jpg',
      'jpeg',
      'png',
      'webp',
      'gif',
      'avif',
      'heic',
      'heif',
    ].includes(extension)
  ) {
    return 'image';
  }

  if (
    [
      'mp4',
      'mov',
      'webm',
      'm4v',
      'avi',
      'mkv',
    ].includes(extension)
  ) {
    return 'video';
  }

  return 'raw';
}

module.exports = {
  getStorageConfig,
  extensionOf,
  toPublicId,
  resourceTypeOf,
};
