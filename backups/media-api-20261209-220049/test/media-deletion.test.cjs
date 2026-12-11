require('dotenv').config();

const test = require('node:test');

const assert = require('node:assert/strict');

const {
  validateDeletionStorage,
  selectReplacementCover,
} = require(
  '../src/services/media-deletion-service.cjs'
);

const {
  DELETION_POLICY,
} = require(
  '../src/config/deletion-policy.cjs'
);

// ========================================
// TEST FIXTURES
// ========================================

function createMedia(overrides = {}) {
  return {
    objectKey:
      'properties/owner-001/property-001/' +
      'finalized/media-001/version.webp',

    storageVersionId: 'storage-version-001',

    reservedBytes: 2048,

    thumbnailObjectKey: '',

    ...overrides,
  };
}

function validate(media) {
  return validateDeletionStorage({
    media,

    ownerId: 'owner-001',

    propertyId: 'property-001',

    mediaId: 'media-001',
  });
}

function photo(
  id,
  sortOrder = 0,
  overrides = {},
) {
  return {
    id,

    sortOrder,

    type: 'image',

    status: 'ready',

    ...overrides,
  };
}

// ========================================
// STORAGE VALIDATION
// ========================================

test('Accepts finalized storage reference', () => {
  const result = validate(createMedia());

  assert.equal(
    result.versionId,
    'storage-version-001',
  );

  assert.equal(
    result.reservedBytes,
    2048,
  );
});

test('Rejects another owner storage key', () => {
  assert.throws(
    () => validate(createMedia({
      objectKey:
        'properties/other-owner/property-001/' +
        'finalized/media-001/version.webp',
    })),

    (error) =>
      error.code === 'INVALID_STORAGE_REFERENCE',
  );
});

test('Rejects another property storage key', () => {
  assert.throws(
    () => validate(createMedia({
      objectKey:
        'properties/owner-001/other-property/' +
        'finalized/media-001/version.webp',
    })),
  );
});

test('Rejects another media storage key', () => {
  assert.throws(
    () => validate(createMedia({
      objectKey:
        'properties/owner-001/property-001/' +
        'finalized/other-media/version.webp',
    })),
  );
});

test('Rejects temporary storage key', () => {
  assert.throws(
    () => validate(createMedia({
      objectKey:
        'staging/session-001/media-001',
    })),
  );
});

test('Rejects missing storage version', () => {
  assert.throws(
    () => validate(createMedia({
      storageVersionId: null,
    })),

    (error) =>
      error.code === 'STORAGE_VERSION_REQUIRED',
  );
});

test('Rejects empty storage version', () => {
  assert.throws(
    () => validate(createMedia({
      storageVersionId: '',
    })),
  );
});

test('Rejects missing reserved bytes', () => {
  assert.throws(
    () => validate(createMedia({
      reservedBytes: undefined,
    })),
  );
});

test('Rejects negative reserved bytes', () => {
  assert.throws(
    () => validate(createMedia({
      reservedBytes: -100,
    })),
  );
});

test('Rejects fractional reserved bytes', () => {
  assert.throws(
    () => validate(createMedia({
      reservedBytes: 100.5,
    })),
  );
});

test('Rejects zero reserved bytes', () => {
  assert.throws(
    () => validate(createMedia({
      reservedBytes: 0,
    })),
  );
});

test('Rejects unsupported thumbnail cleanup', () => {
  assert.throws(
    () => validate(createMedia({
      thumbnailObjectKey:
        'properties/thumbnail.webp',
    })),

    (error) =>
      error.code === 'THUMBNAIL_CLEANUP_REQUIRED',
  );
});

// ========================================
// COVER REPLACEMENT
// ========================================

test('Returns null for empty collection', () => {
  assert.equal(
    selectReplacementCover([], 'deleted'),
    null,
  );
});

test('Excludes photograph being deleted', () => {
  const result = selectReplacementCover(
    [
      photo('deleted'),
      photo('replacement', 1),
    ],

    'deleted',
  );

  assert.equal(
    result.id,
    'replacement',
  );
});

test('Selects lowest display order', () => {
  const result = selectReplacementCover(
    [
      photo('third', 3),
      photo('first', 1),
      photo('second', 2),
    ],

    'deleted',
  );

  assert.equal(result.id, 'first');
});

test('Excludes pending photographs', () => {
  const result = selectReplacementCover(
    [
      photo('pending', 0, {
        status: 'pending',
      }),

      photo('ready', 1),
    ],

    'deleted',
  );

  assert.equal(result.id, 'ready');
});

test('Excludes deleting photographs', () => {
  const result = selectReplacementCover(
    [
      photo('deleting', 0, {
        status: 'deleting',
      }),
    ],

    'deleted',
  );

  assert.equal(result, null);
});

test('Excludes videos', () => {
  const result = selectReplacementCover(
    [
      photo('video', 0, {
        type: 'video',
      }),
    ],

    'deleted',
  );

  assert.equal(result, null);
});

test('Excludes panoramas', () => {
  const result = selectReplacementCover(
    [
      photo('panorama', 0, {
        type: 'panorama',
      }),
    ],

    'deleted',
  );

  assert.equal(result, null);
});

test('Uses document ID as deterministic tie breaker', () => {
  const result = selectReplacementCover(
    [
      photo('b', 1),
      photo('a', 1),
    ],

    'deleted',
  );

  assert.equal(result.id, 'a');
});

test('Does not mutate original collection', () => {
  const items = [
    photo('second', 2),
    photo('first', 1),
  ];

  selectReplacementCover(
    items,
    'deleted',
  );

  assert.equal(items[0].id, 'second');
});

// ========================================
// DELETION SAFETY GATE
// ========================================

test('Deletion pipeline remains disabled', () => {
  assert.equal(
    DELETION_POLICY.pipelineReady,
    false,
  );

  assert.equal(
    DELETION_POLICY.enabled,
    false,
  );
});