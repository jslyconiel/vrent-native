const {
  FREE_TIER_POLICY,
} = require('../config/free-tier-policy.cjs');

const {
  getStorageConfig,
} = require('../config/storage.cjs');

class FreeTierGuardError extends Error {
  constructor(
    message,
    code = 'FREE_TIER_GUARD_ERROR',
    statusCode = 503
  ) {
    super(message);

    this.name = 'FreeTierGuardError';

    this.code = code;

    this.statusCode = statusCode;
  }
}

let cached = null;
let cachedAt = 0;
let pending = null;

function percent(value) {
  if (
    typeof value !== 'number' ||
    !Number.isFinite(value)
  ) {
    return 0;
  }

  return value;
}

function readLimit(report, key) {
  const section = report?.[key];

  return {
    usage: Number(section?.usage ?? 0),
    limit: Number(section?.limit ?? 0),
    usedPercent: percent(section?.used_percent),
  };
}

async function readUsage() {
  if (!FREE_TIER_POLICY.enabled) {
    return null;
  }

  const now = Date.now();

  if (
    cached &&
    now - cachedAt <
      FREE_TIER_POLICY.usageCacheMilliseconds
  ) {
    return cached;
  }

  if (pending) {
    return pending;
  }

  pending = (async () => {
    try {
      const { cloudinary } = getStorageConfig();

      const report = await cloudinary.api.usage();

      if (
        !report ||
        typeof report !== 'object'
      ) {
        throw new Error('Invalid usage report.');
      }

      cached = report;
      cachedAt = Date.now();

      return report;
    } catch (error) {
      console.error('[FREE TIER GUARD] Usage check failed:', {
        name: error?.name,
        httpCode: Number(error?.http_code) || null,
      });
      throw new FreeTierGuardError(
        'Cloudinary usage could not be verified. ' +
          'Uploads are paused until the free-tier ' +
          'balance is confirmed.',
        'FREE_TIER_USAGE_UNAVAILABLE'
      );
    } finally {
      pending = null;
    }
  })();

  return pending;
}

function evaluateUsage(report, request) {
  const reasons = [];

  const credits = report?.credits;

  if (
    !credits ||
    typeof credits.used_percent !== 'number' ||
    !Number.isFinite(credits.used_percent) ||
    credits.used_percent < 0 ||
    !Number.isFinite(credits.limit) ||
    credits.limit <= 0
  ) {
    reasons.push(
      'Cloudinary credit usage could not be verified.'
    );
  } else if (
    credits.used_percent >=
    FREE_TIER_POLICY.maximumUsedPercent
  ) {
    reasons.push(
      'Cloudinary credit usage has reached the safe limit.'
    );
  }

  if (
    !Number.isFinite(report?.storage?.usage) ||
    report.storage.usage < 0
  ) {
    reasons.push(
      'Cloudinary storage usage could not be verified.'
    );
  }

  const plan = String(report.plan ?? '').toLowerCase();

  if (
    FREE_TIER_POLICY.requireFreePlan &&
    !plan.includes('free')
  ) {
    reasons.push(
      'The storage account is not on the Free plan.'
    );
  }

  const storage = readLimit(report, 'storage');
  const bandwidth = readLimit(report, 'bandwidth');
  const transformations = readLimit(
    report,
    'transformations'
  );

  if (
    storage.usage +
      Number(request?.additionalBytes ?? 0) >
      FREE_TIER_POLICY.maximumStorageBytes
  ) {
    reasons.push(
      'The conservative free-tier storage ceiling has been reached.'
    );
  }

  for (const [name, section] of Object.entries({
    storage,
    bandwidth,
    transformations,
  })) {
    if (
      section.usedPercent >
      FREE_TIER_POLICY.maximumUsedPercent
    ) {
      reasons.push(
        `The Cloudinary ${name} allowance is above the safe limit.`
      );
    }
  }

  const mediaLimits = report.media_limits ?? {};

  if (
    Number(
      mediaLimits.image_max_size_bytes ?? 0
    ) < FREE_TIER_POLICY.maximumImageBytes
  ) {
    reasons.push(
      'The storage plan no longer allows VRent image sizes.'
    );
  }

  if (
    request?.mediaType === 'video' &&
    Number(
      mediaLimits.video_max_size_bytes ?? 0
    ) < FREE_TIER_POLICY.maximumVideoBytes
  ) {
    reasons.push(
      'The storage plan no longer allows VRent video sizes.'
    );
  }

  const maximumForType =
    request?.mediaType === 'video'
      ? FREE_TIER_POLICY.maximumVideoBytes
      : request?.mediaType === 'image'
      ? FREE_TIER_POLICY.maximumImageBytes
      : null;

  if (
    maximumForType !== null &&
    Number(request?.fileSize ?? 0) > maximumForType
  ) {
    reasons.push(
      'The selected file exceeds the free-tier upload limit.'
    );
  }

  return {
    allowed: reasons.length === 0,
    reasons,
    snapshot: {
      plan: report.plan ?? 'unknown',
      storageBytes: storage.usage,
      storageLimitBytes: storage.limit,
      storageUsedPercent: storage.usedPercent,
      bandwidthUsedPercent: bandwidth.usedPercent,
      transformationsUsedPercent:
        transformations.usedPercent,
    },
  };
}

async function assertUploadAllowed(request) {
  if (!FREE_TIER_POLICY.enabled) {
    return {
      allowed: true,
      checked: false,
      reasons: [],
    };
  }

  const report = await readUsage();

  const result = evaluateUsage(report, request);

  if (!result.allowed) {
    throw new FreeTierGuardError(
      result.reasons.join(' '),
      'FREE_TIER_LIMIT'
    );
  }

  return {
    allowed: true,
    checked: true,
    reasons: [],
    snapshot: result.snapshot,
  };
}

async function getStatus() {
  if (!FREE_TIER_POLICY.enabled) {
    return {
      enabled: false,
      allowed: true,
      checked: false,
      reasons: [],
    };
  }

  try {
    const report = await readUsage();

    const result = evaluateUsage(report);

    return {
      enabled: true,
      allowed: result.allowed,
      checked: true,
      reasons: result.reasons,
      snapshot: result.snapshot,
    };
  } catch (error) {
    return {
      enabled: true,
      allowed: false,
      checked: false,
      reasons: [error.message],
    };
  }
}

function invalidateCache() {
  cached = null;
  cachedAt = 0;
}

module.exports = {
  FreeTierGuardError,
  assertUploadAllowed,
  evaluateUsage,
  getStatus,
  invalidateCache,
};

