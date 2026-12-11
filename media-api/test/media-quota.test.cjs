const {
  test,
} = require('node:test');

const assert = require('node:assert/strict');

const {
  MEDIA_CONFIG,
} = require('../src/config/media.cjs');

const {
  emptyQuota,
  normalizeQuota,
  reserveQuota,
  completeQuota,
  releaseQuota,
  quotaSummary,
} = require(
  '../src/services/media-quota-service.cjs'
);

const MB = 1024 * 1024;

function quota() {
  return emptyQuota(
    'property-001',
    'owner-001'
  );
}

// ==========================================
// INITIAL QUOTA
// ==========================================

test('Creates empty property quota', () => {
  const result = quota();

  assert.equal(result.images, 0);

  assert.equal(result.videos, 0);

  assert.equal(result.panoramas, 0);

  assert.equal(result.pendingUploads, 0);

  assert.equal(result.totalBytes, 0);
});

// ==========================================
// MEDIA RESERVATIONS
// ==========================================

test('Reserves image quota', () => {
  const result = reserveQuota(
    quota(),
    'image',
    MB
  );

  assert.equal(result.images, 1);

  assert.equal(result.pendingUploads, 1);

  assert.equal(result.totalBytes, MB);
});

test('Reserves video quota', () => {
  const result = reserveQuota(
    quota(),
    'video',
    50 * MB
  );

  assert.equal(result.videos, 1);

  assert.equal(result.totalBytes, 50 * MB);
});

test('Reserves panorama quota', () => {
  const result = reserveQuota(
    quota(),
    'panorama',
    10 * MB
  );

  assert.equal(result.panoramas, 1);
});

// ==========================================
// MEDIA LIMITS
// ==========================================

test('Rejects image limit overflow', () => {
  const current = {
    ...quota(),
    images: 15,
  };

  assert.throws(
    () => reserveQuota(
      current,
      'image',
      MB
    ),

    {
      code: 'MEDIA_ITEM_LIMIT',
    }
  );
});

test('Rejects video limit overflow', () => {
  const current = {
    ...quota(),
    videos: 2,
  };

  assert.throws(
    () => reserveQuota(
      current,
      'video',
      MB
    ),

    {
      code: 'MEDIA_ITEM_LIMIT',
    }
  );
});

test('Rejects panorama limit overflow', () => {
  const current = {
    ...quota(),
    panoramas: 8,
  };

  assert.throws(
    () => reserveQuota(
      current,
      'panorama',
      MB
    ),

    {
      code: 'MEDIA_ITEM_LIMIT',
    }
  );
});

test('Rejects too many pending uploads', () => {
  const current = {
    ...quota(),
    pendingUploads: 5,
  };

  assert.throws(
    () => reserveQuota(
      current,
      'image',
      MB
    ),

    {
      code: 'PENDING_UPLOAD_LIMIT',
    }
  );
});

test('Rejects property storage overflow', () => {
  const current = {
    ...quota(),

    totalBytes:
      MEDIA_CONFIG.maximumPropertyBytes,
  };

  assert.throws(
    () => reserveQuota(
      current,
      'image',
      MB
    ),

    {
      code: 'PROPERTY_STORAGE_LIMIT',
    }
  );
});

test('Rejects unsupported media type', () => {
  assert.throws(
    () => reserveQuota(
      quota(),
      'document',
      MB
    ),

    {
      code: 'INVALID_MEDIA_TYPE',
    }
  );
});

test('Rejects oversized image', () => {
  assert.throws(
    () => reserveQuota(
      quota(),
      'image',
      11 * MB
    ),

    {
      code: 'INVALID_FILE_SIZE',
    }
  );
});

test('Rejects zero file size', () => {
  assert.throws(
    () => reserveQuota(
      quota(),
      'image',
      0
    ),

    {
      code: 'INVALID_FILE_SIZE',
    }
  );
});

// ==========================================
// UPLOAD COMPLETION
// ==========================================

test('Completion preserves storage quota', () => {
  const reserved = reserveQuota(
    quota(),
    'image',
    MB
  );

  const completed =
    completeQuota(reserved);

  assert.equal(completed.images, 1);

  assert.equal(completed.pendingUploads, 0);

  assert.equal(completed.totalBytes, MB);
});

test('Rejects completion without reservation', () => {
  assert.throws(
    () => completeQuota(quota()),

    {
      code: 'INVALID_QUOTA_STATE',
    }
  );
});

// ==========================================
// QUOTA RELEASE
// ==========================================

test('Releases pending upload quota', () => {
  const reserved = reserveQuota(
    quota(),
    'image',
    MB
  );

  const released = releaseQuota(
    reserved,
    'image',
    MB,
    true
  );

  assert.equal(released.images, 0);

  assert.equal(released.pendingUploads, 0);

  assert.equal(released.totalBytes, 0);
});

test('Releases completed media quota', () => {
  const reserved = reserveQuota(
    quota(),
    'video',
    20 * MB
  );

  const completed =
    completeQuota(reserved);

  const released = releaseQuota(
    completed,
    'video',
    20 * MB,
    false
  );

  assert.equal(released.videos, 0);

  assert.equal(released.pendingUploads, 0);

  assert.equal(released.totalBytes, 0);
});

test('Rejects quota underflow', () => {
  assert.throws(
    () => releaseQuota(
      quota(),
      'image',
      MB,
      true
    ),

    {
      code: 'INVALID_QUOTA_STATE',
    }
  );
});

// ==========================================
// OWNERSHIP AND DATA INTEGRITY
// ==========================================

test('Rejects quota ownership mismatch', () => {
  assert.throws(
    () => normalizeQuota(
      quota(),
      'property-001',
      'other-owner'
    ),

    {
      code: 'QUOTA_OWNERSHIP_MISMATCH',
    }
  );
});

test('Rejects corrupted quota values', () => {
  const corrupted = {
    ...quota(),
    images: -1,
  };

  assert.throws(
    () => normalizeQuota(
      corrupted,
      'property-001',
      'owner-001'
    ),

    {
      code: 'INVALID_QUOTA_STATE',
    }
  );
});

test('Returns correct quota summary', () => {
  const reserved = reserveQuota(
    quota(),
    'image',
    MB
  );

  const summary =
    quotaSummary(reserved);

  assert.equal(summary.images.used, 1);

  assert.equal(summary.images.remaining, 14);

  assert.equal(summary.videos.remaining, 2);

  assert.equal(summary.panoramas.remaining, 8);

  assert.equal(summary.storage.usedBytes, MB);
});

test('Reservation does not mutate original quota', () => {
  const original = quota();

  reserveQuota(
    original,
    'image',
    MB
  );

  assert.equal(original.images, 0);

  assert.equal(original.totalBytes, 0);
});