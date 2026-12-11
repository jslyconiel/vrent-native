require('dotenv').config();

const test = require('node:test');

const assert = require('node:assert/strict');

const {
  validateIds,
  validateCaption,
  MediaManagementError,
} = require(
  '../src/services/media-management-service.cjs'
);

// ========================================
// DOCUMENT ID TESTS
// ========================================

test('Accepts valid document IDs', () => {
  assert.doesNotThrow(() => {
    validateIds(
      'property-001',
      'media-001',
    );
  });
});

test('Rejects invalid property ID', () => {
  assert.throws(
    () => validateIds(
      '../property',
      'media-001',
    ),

    (error) =>
      error.code === 'INVALID_PROPERTY_ID',
  );
});

test('Rejects invalid media ID', () => {
  assert.throws(
    () => validateIds(
      'property-001',
      '../media',
    ),

    (error) =>
      error.code === 'INVALID_MEDIA_ID',
  );
});

test('Rejects empty media ID', () => {
  assert.throws(
    () => validateIds(
      'property-001',
      '',
    ),
  );
});

test('Rejects excessively long media ID', () => {
  assert.throws(
    () => validateIds(
      'property-001',
      'a'.repeat(129),
    ),
  );
});

test('Rejects non-string media ID', () => {
  assert.throws(
    () => validateIds(
      'property-001',
      123,
    ),
  );
});

// ========================================
// CAPTION TESTS
// ========================================

test('Accepts valid caption', () => {
  assert.equal(
    validateCaption(
      'Private room with balcony',
    ),

    'Private room with balcony',
  );
});

test('Trims caption whitespace', () => {
  assert.equal(
    validateCaption(
      '  Spacious bedroom  ',
    ),

    'Spacious bedroom',
  );
});

test('Accepts empty caption', () => {
  assert.equal(
    validateCaption(''),
    '',
  );
});

test('Accepts maximum caption length', () => {
  assert.equal(
    validateCaption(
      'a'.repeat(500),
    ).length,

    500,
  );
});

test('Rejects excessive caption length', () => {
  assert.throws(
    () => validateCaption(
      'a'.repeat(501),
    ),

    (error) =>
      error.code === 'INVALID_CAPTION',
  );
});

test('Rejects numeric caption', () => {
  assert.throws(
    () => validateCaption(123),
  );
});

test('Rejects null caption', () => {
  assert.throws(
    () => validateCaption(null),
  );
});

test('Rejects object caption', () => {
  assert.throws(
    () => validateCaption({
      text: 'Bedroom',
    }),
  );
});

test('Accepts Unicode caption', () => {
  assert.equal(
    validateCaption(
      'Maanyag nga kwarto 🏠',
    ),

    'Maanyag nga kwarto 🏠',
  );
});

// ========================================
// ERROR MODEL
// ========================================

test('Management error preserves status and code', () => {
  const error = new MediaManagementError(
    'Access denied.',
    403,
    'ACCESS_DENIED',
  );

  assert.equal(error.statusCode, 403);

  assert.equal(error.code, 'ACCESS_DENIED');

  assert.equal(
    error.message,
    'Access denied.',
  );
});