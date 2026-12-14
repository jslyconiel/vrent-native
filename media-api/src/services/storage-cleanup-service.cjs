const {
  deleteObject,
} = require('./storage-service.cjs');

// ==========================================
// DELETE AN EXACT STORED ASSET
// ==========================================

async function deleteAllObjectVersions(
  objectKey
) {
  if (
    typeof objectKey !== 'string' ||
    !objectKey.startsWith('properties/') ||
    objectKey.endsWith('/')
  ) {
    throw new Error(
      'Invalid cleanup object key.'
    );
  }

  // Cloudinary removes the asset and its
  // derived versions in one operation.
  await deleteObject(objectKey);

  return 1;
}

module.exports = {
  deleteAllObjectVersions,
};
