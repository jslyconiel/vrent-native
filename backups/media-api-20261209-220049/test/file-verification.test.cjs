const {
  test,
} = require('node:test');

const assert = require('node:assert/strict');

const sharp = require('sharp');

const {
  verifyFile,
} = require(
  '../src/services/file-verification-service.cjs'
);

// ==========================================
// GENERATE TEST IMAGE
// ==========================================

async function createImage({
  width = 1920,
  height = 1080,
  format = 'jpeg',
} = {}) {
  return sharp({
    create: {
      width,

      height,

      channels: 3,

      background: '#176B45',
    },
  })
    .toFormat(format)
    .toBuffer();
}

async function verifyImage(
  buffer,
  mediaType = 'image',
  contentType = 'image/jpeg'
) {
  return verifyFile({
    buffer,

    mediaType,

    contentType,

    expectedSize: buffer.length,
  });
}

// ==========================================
// VALID FILES
// ==========================================

test('Accepts valid JPEG photograph', async () => {
  const buffer = await createImage();

  const result =
    await verifyImage(buffer);

  assert.equal(result.verified, true);

  assert.equal(result.width, 1920);

  assert.equal(result.height, 1080);
});

test('Converts photograph to WebP', async () => {
  const buffer = await createImage();

  const result =
    await verifyImage(buffer);

  assert.equal(
    result.contentType,
    'image/webp'
  );

  assert.equal(
    result.extension,
    'webp'
  );
});

test('Accepts valid PNG photograph', async () => {
  const buffer = await createImage({
    format: 'png',
  });

  const result = await verifyImage(
    buffer,
    'image',
    'image/png'
  );

  assert.equal(result.verified, true);
});

test('Accepts valid WebP photograph', async () => {
  const buffer = await createImage({
    format: 'webp',
  });

  const result = await verifyImage(
    buffer,
    'image',
    'image/webp'
  );

  assert.equal(result.verified, true);
});

test('Resizes large photographs', async () => {
  const buffer = await createImage({
    width: 4000,
    height: 3000,
  });

  const result =
    await verifyImage(buffer);

  assert.equal(result.width, 1920);

  assert.equal(result.height, 1440);
});

// ==========================================
// INVALID FILES
// ==========================================

test('Rejects empty files', async () => {
  await assert.rejects(
    () => verifyImage(
      Buffer.alloc(0)
    ),

    {
      code: 'EMPTY_FILE',
    }
  );
});

test('Rejects fake JPEG content', async () => {
  const buffer = Buffer.from(
    'This is not a photograph.'
  );

  await assert.rejects(
    () => verifyImage(buffer),

    {
      code: 'UNKNOWN_FILE_FORMAT',
    }
  );
});

test('Rejects mismatched file size', async () => {
  const buffer = await createImage();

  await assert.rejects(
    () => verifyFile({
      buffer,

      mediaType: 'image',

      contentType: 'image/jpeg',

      expectedSize:
        buffer.length + 1,
    }),

    {
      code: 'FILE_SIZE_MISMATCH',
    }
  );
});

test('Rejects mismatched content type', async () => {
  const buffer = await createImage({
    format: 'png',
  });

  await assert.rejects(
    () => verifyImage(
      buffer,
      'image',
      'image/jpeg'
    ),

    {
      code: 'CONTENT_TYPE_MISMATCH',
    }
  );
});

test('Rejects unsupported media type', async () => {
  const buffer = await createImage();

  await assert.rejects(
    () => verifyImage(
      buffer,
      'document'
    ),

    {
      code: 'INVALID_MEDIA_TYPE',
    }
  );
});

test('Rejects tiny images', async () => {
  const buffer = await createImage({
    width: 100,
    height: 100,
  });

  await assert.rejects(
    () => verifyImage(buffer),

    {
      code: 'IMAGE_TOO_SMALL',
    }
  );
});

// ==========================================
// PANORAMA VERIFICATION
// ==========================================

test('Accepts valid 2:1 panorama', async () => {
  const buffer = await createImage({
    width: 4096,
    height: 2048,
  });

  const result = await verifyImage(
    buffer,
    'panorama'
  );

  assert.equal(result.verified, true);

  assert.equal(
    result.width / result.height,
    2
  );
});

test('Rejects incorrect panorama ratio', async () => {
  const buffer = await createImage({
    width: 1920,
    height: 1080,
  });

  await assert.rejects(
    () => verifyImage(
      buffer,
      'panorama'
    ),

    {
      code: 'INVALID_PANORAMA_RATIO',
    }
  );
});

test('Rejects low resolution panorama', async () => {
  const buffer = await createImage({
    width: 1024,
    height: 512,
  });

  await assert.rejects(
    () => verifyImage(
      buffer,
      'panorama'
    ),

    {
      code: 'PANORAMA_TOO_SMALL',
    }
  );
});

test('Processed image has no EXIF metadata', async () => {
  const buffer = await sharp({
    create: {
      width: 800,

      height: 600,

      channels: 3,

      background: '#C6A15B',
    },
  })
    .withMetadata()
    .jpeg()
    .toBuffer();

  const result =
    await verifyImage(buffer);

  const metadata = await sharp(
    result.buffer
  ).metadata();

  assert.equal(
    metadata.exif,
    undefined
  );
});