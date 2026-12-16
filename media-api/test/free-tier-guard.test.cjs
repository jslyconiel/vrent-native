const test = require('node:test');
const assert = require('node:assert/strict');

const {
  evaluateUsage,
} = require('../src/services/free-tier-guard-service.cjs');

function freeReport(overrides = {}) {
  return {
    plan: 'Free',
    credits: {
      usage: 100,
      limit: 22500,
      used_percent: 1,
    },
    storage: {
      usage: 1024 * 1024 * 1024,
      limit: 25 * 1024 * 1024 * 1024,
      used_percent: 4,
    },
    bandwidth: {
      usage: 100 * 1024 * 1024,
      limit: 2 * 1024 * 1024 * 1024,
      used_percent: 5,
    },
    transformations: {
      usage: 100,
      limit: 25000,
      used_percent: 1,
    },
    media_limits: {
      image_max_size_bytes: 100 * 1024 * 1024,
      video_max_size_bytes: 100 * 1024 * 1024,
    },
    ...overrides,
  };
}

test('free-plan usage within the conservative ceiling allows uploads', () => {
  const result = evaluateUsage(freeReport(), {
    mediaType: 'image',
    fileSize: 5 * 1024 * 1024,
  });

  assert.equal(result.allowed, true);
  assert.deepEqual(result.reasons, []);
});

test('a non-free plan pauses uploads', () => {
  const result = evaluateUsage(freeReport({ plan: 'Basic' }), {
    mediaType: 'image',
    fileSize: 5 * 1024 * 1024,
  });

  assert.equal(result.allowed, false);
  assert.match(result.reasons.join(' '), /not on the Free plan/i);
});

test('files above the conservative video ceiling are rejected', () => {
  const result = evaluateUsage(freeReport(), {
    mediaType: 'video',
    fileSize: (50 * 1024 * 1024) + 1,
  });

  assert.equal(result.allowed, false);
  assert.match(result.reasons.join(' '), /free-tier upload limit/i);
});

test('high storage usage pauses uploads', () => {
  const result = evaluateUsage(
    freeReport({
      storage: {
        usage: 21 * 1024 * 1024 * 1024,
        limit: 25 * 1024 * 1024 * 1024,
        used_percent: 84,
      },
    }),
    {
      mediaType: 'image',
      fileSize: 5 * 1024 * 1024,
    }
  );

  assert.equal(result.allowed, false);
  assert.match(result.reasons.join(' '), /ceiling|safe limit/i);
});
