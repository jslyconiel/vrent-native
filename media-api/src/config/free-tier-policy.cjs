const MB = 1024 * 1024;
const GB = 1024 * MB;

function integerEnv(
  name,
  fallback,
  minimum,
  maximum
) {
  const raw = process.env[name];

  if (raw === undefined || raw === '') {
    return fallback;
  }

  const parsed = Number(raw);

  if (
    !Number.isInteger(parsed) ||
    parsed < minimum ||
    parsed > maximum
  ) {
    throw new Error(
      `${name} must be an integer between ${minimum} and ${maximum}.`
    );
  }

  return parsed;
}

const FREE_TIER_POLICY = Object.freeze({
  // Fail closed by default: uploads stop if Cloudinary usage
  // cannot be verified, keeping the deployment at zero cost.
  enabled:
    process.env.MEDIA_FREE_TIER_GUARD !== 'false',

  maximumUsedPercent: integerEnv(
    'CLOUDINARY_MAX_USED_PERCENT',
    70,
    10,
    100
  ),

  maximumStorageBytes: integerEnv(
    'CLOUDINARY_MAX_STORAGE_BYTES',
    20 * GB,
    1 * GB,
    25 * GB
  ),

  maximumImageBytes: integerEnv(
    'CLOUDINARY_MAX_IMAGE_BYTES',
    10 * MB,
    1 * MB,
    10 * MB
  ),

  maximumVideoBytes: integerEnv(
    'CLOUDINARY_MAX_VIDEO_BYTES',
    50 * MB,
    1 * MB,
    100 * MB
  ),

  usageCacheMilliseconds: integerEnv(
    'CLOUDINARY_USAGE_CACHE_MS',
    5 * 60 * 1000,
    30 * 1000,
    30 * 60 * 1000
  ),

  requireFreePlan:
    process.env.CLOUDINARY_REQUIRE_FREE_PLAN !==
    'false',
});

module.exports = {
  FREE_TIER_POLICY,
};
