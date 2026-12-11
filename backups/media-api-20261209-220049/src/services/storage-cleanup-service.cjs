const {
  ListObjectVersionsCommand,
  DeleteObjectCommand,
} = require('@aws-sdk/client-s3');

const {
  storage,
  bucket,
} = require('../config/storage.cjs');

// ==========================================
// DELETE ALL VERSIONS OF AN EXACT KEY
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

  let deleted = 0;

  // Bounded work per cleanup attempt.

  for (let round = 0; round < 20; round++) {
    const result = await storage.send(
      new ListObjectVersionsCommand({
        Bucket: bucket,

        Prefix: objectKey,

        MaxKeys: 100,
      })
    );

    const versions = [
      ...(result.Versions || []),
      ...(result.DeleteMarkers || []),
    ].filter(
      item => item.Key === objectKey
    );

    if (versions.length === 0) {
      if (result.IsTruncated) {
        throw new Error(
          'Incomplete object version listing.'
        );
      }

      return deleted;
    }

    for (const version of versions) {
      if (!version.VersionId) {
        throw new Error(
          'Missing storage version ID.'
        );
      }

      await storage.send(
        new DeleteObjectCommand({
          Bucket: bucket,

          Key: objectKey,

          VersionId: version.VersionId,
        })
      );

      deleted++;
    }
  }

  throw new Error(
    'Cleanup batch limit reached. Retry required.'
  );
}

module.exports = {
  deleteAllObjectVersions,
};