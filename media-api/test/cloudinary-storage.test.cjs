const test = require('node:test');

const assert = require('node:assert/strict');

process.env.CLOUDINARY_CLOUD_NAME = 'demo';
process.env.CLOUDINARY_API_KEY = '123456789012345';
process.env.CLOUDINARY_API_SECRET = 'test-secret';
process.env.CLOUDINARY_ASSET_TYPE = 'authenticated';
process.env.MEDIA_UPLOAD_ENABLED = 'true';

const { v2: cloudinary } = require('cloudinary');

const {
  createUploadUrl,
  createReadUrl,
  deleteObject,
} = require('../src/services/storage-service.cjs');

const {
  getStorageConfig,
} = require('../src/config/storage.cjs');

const IMAGE_KEY =
  'properties/owner1/property1/image/media1.jpg';

const FINALIZED_KEY =
  'properties/owner1/property1/finalized/media1/version1.webp';

const VIDEO_KEY =
  'properties/owner1/property1/finalized/media1/version1.mp4';

test('Signs a Cloudinary direct upload', async () => {
  const authorization = await createUploadUrl({
    objectKey: IMAGE_KEY,
    contentType: 'image/jpeg',
    fileSize: 1024,
  });

  assert.equal(authorization.method, 'POST');

  assert.equal(
    authorization.url,
    'https://api.cloudinary.com/v1_1/demo/auto/upload'
  );

  assert.deepEqual(authorization.headers, {});

  assert.equal(
    authorization.fields.public_id,
    'properties/owner1/property1/image/media1'
  );

  assert.equal(
    authorization.fields.api_key,
    '123456789012345'
  );

  assert.equal(
    authorization.fields.type,
    'authenticated'
  );

  assert.equal(
    typeof authorization.fields.timestamp,
    'string'
  );

  const expected =
    cloudinary.utils.api_sign_request(
      {
        public_id: authorization.fields.public_id,
        timestamp: authorization.fields.timestamp,
        type: authorization.fields.type,
      },
      process.env.CLOUDINARY_API_SECRET
    );

  assert.equal(
    authorization.fields.signature,
    expected
  );

  assert.equal(authorization.contentLength, 1024);
});

test('Creates signed authenticated image URLs', async () => {
  const url = await createReadUrl(
    FINALIZED_KEY,
    '1740000000'
  );

  assert.ok(
    url.startsWith(
      'https://res.cloudinary.com/demo/image/authenticated/s--'
    )
  );

  assert.ok(url.includes('/v1740000000/'));

  assert.ok(url.includes(FINALIZED_KEY));
});

test('Creates signed authenticated video URLs', async () => {
  const url = await createReadUrl(VIDEO_KEY);

  assert.ok(
    url.startsWith(
      'https://res.cloudinary.com/demo/video/authenticated/s--'
    )
  );
});

test('Deletes with the authenticated delivery type', async () => {
  const original = cloudinary.uploader.destroy;

  let received = null;

  cloudinary.uploader.destroy = async (publicId, options) => {
    received = { publicId, options };

    return { result: 'ok' };
  };

  try {
    await deleteObject(FINALIZED_KEY);

    assert.equal(
      received.publicId,
      'properties/owner1/property1/finalized/media1/version1'
    );

    assert.equal(received.options.type, 'authenticated');

    assert.equal(received.options.resource_type, 'image');
  } finally {
    cloudinary.uploader.destroy = original;
  }
});

test('Treats a missing asset as an idempotent delete', async () => {
  const original = cloudinary.uploader.destroy;

  cloudinary.uploader.destroy = async () => ({
    result: 'not found',
  });

  try {
    const result = await deleteObject(FINALIZED_KEY);

    assert.equal(result.alreadyDeleted, true);
  } finally {
    cloudinary.uploader.destroy = original;
  }
});

test('Rejects public delivery types', () => {
  const original = process.env.CLOUDINARY_ASSET_TYPE;

  process.env.CLOUDINARY_ASSET_TYPE = 'upload';

  try {
    assert.throws(
      () => getStorageConfig(),
      /CLOUDINARY_ASSET_TYPE/
    );
  } finally {
    process.env.CLOUDINARY_ASSET_TYPE = original;
  }
});
