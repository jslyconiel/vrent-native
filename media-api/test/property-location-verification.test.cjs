
'use strict';

const test = require('node:test');

const assert = require('node:assert/strict');

const {
  createBarangayDirectory,
  normalizeBarangayName,
  isBarangayDirectoryReady,
} = require(
  '../src/services/barangay-validation-service.cjs',
);

const {
  BOUNDARY_STATUS,
} = require(
  '../src/services/geographic-boundary-service.cjs',
);

const {
  validateOwnerAccount,
  validatePropertyOwnership,
  validateAddress,
  validateGeographicLocation,
  requireAuthenticatedUid,
  requirePropertyId,
  verificationMatchesProperty,
  getLocationVerificationConfig,
  createPropertyLocationVerificationService,
} = require(
  '../src/services/property-location-verification-service.cjs',
);

// Fictional directory for unit testing only.

const directory = createBarangayDirectory({
  city: 'Oroquieta City',
  province: 'Misamis Occidental',
  country: 'Philippines',
  verified: true,
  source: 'Unit test fixture',
  version: 'test-v1',
  barangays: ['Sample Barangay'],
});

const owner = {
  role: 'owner',
  isVerified: true,
  isSuspended: false,
};

const property = {
  ownerId: 'owner123',
  city: 'Oroquieta City',
  barangay: 'Sample Barangay',
  location: 'Sample Street',
  latitude: 8.48,
  longitude: 123.80,
  isRestricted: false,
  isPublished: false,
};

const verification = {
  ...property,
  propertyId: 'property123',
  status: 'verified',
  boundaryVersion: 'boundary-v1',
  barangayDirectoryVersion: 'test-v1',
};

const resolveBarangay = (name) =>
  directory.canonicalName(name);

test('normalizes barangay names', () => {
  assert.equal(
    normalizeBarangayName(' Brgy. SAMPLE Barangay '),
    'sample barangay',
  );
});

test('accepts configured test barangay', () => {
  assert.equal(
    directory.isValid('Sample Barangay'),
    true,
  );
});

test('rejects unknown barangay', () => {
  assert.equal(
    directory.isValid('Unknown Barangay'),
    false,
  );
});

test('rejects duplicate barangays', () => {
  assert.throws(() => {
    createBarangayDirectory({
      barangays: ['Sample', 'sample'],
    });
  });
});

test('configured Oroquieta directory is available', () => {
  assert.equal(isBarangayDirectoryReady(), true);
});

test('accepts authenticated UID', () => {
  assert.doesNotThrow(() => {
    requireAuthenticatedUid('owner123');
  });
});

test('rejects missing UID', () => {
  assert.throws(() => {
    requireAuthenticatedUid(null);
  });
});

test('rejects invalid property ID', () => {
  assert.throws(() => {
    requirePropertyId('../property');
  });
});

test('accepts active verified owner', () => {
  assert.doesNotThrow(() => {
    validateOwnerAccount(owner);
  });
});

test('rejects renter account', () => {
  assert.throws(() => {
    validateOwnerAccount({
      ...owner,
      role: 'renter',
    });
  });
});

test('rejects unverified owner', () => {
  assert.throws(() => {
    validateOwnerAccount({
      ...owner,
      isVerified: false,
    });
  });
});

test('rejects suspended owner', () => {
  assert.throws(() => {
    validateOwnerAccount({
      ...owner,
      isSuspended: true,
    });
  });
});

test('rejects missing owner account', () => {
  assert.throws(() => {
    validateOwnerAccount(null);
  });
});

test('accepts property ownership', () => {
  assert.doesNotThrow(() => {
    validatePropertyOwnership(
      property,
      'owner123',
    );
  });
});

test('rejects another owner property', () => {
  assert.throws(() => {
    validatePropertyOwnership(
      property,
      'owner456',
    );
  });
});

test('rejects restricted property', () => {
  assert.throws(() => {
    validatePropertyOwnership(
      {
        ...property,
        isRestricted: true,
      },
      'owner123',
    );
  });
});

test('accepts valid address fixture', () => {
  const address = validateAddress(
    property,
    resolveBarangay,
  );

  assert.equal(address.city, 'Oroquieta City');

  assert.equal(
    address.barangay,
    'Sample Barangay',
  );
});

test('rejects unsupported city', () => {
  assert.throws(() => {
    validateAddress(
      {
        ...property,
        city: 'Ozamiz City',
      },
      resolveBarangay,
    );
  });
});

test('rejects noncanonical city', () => {
  assert.throws(() => {
    validateAddress(
      {
        ...property,
        city: 'oroquieta',
      },
      resolveBarangay,
    );
  });
});

test('rejects unknown barangay address', () => {
  assert.throws(() => {
    validateAddress(
      {
        ...property,
        barangay: 'Unknown Barangay',
      },
      resolveBarangay,
    );
  });
});

test('rejects blank address', () => {
  assert.throws(() => {
    validateAddress(
      {
        ...property,
        location: '   ',
      },
      resolveBarangay,
    );
  });
});

test('accepts simulated inside boundary result', () => {
  const coordinates = validateGeographicLocation(
    property,
    () => BOUNDARY_STATUS.INSIDE,
  );

  assert.equal(coordinates.latitude, 8.48);

  assert.equal(coordinates.longitude, 123.80);
});

test('rejects simulated outside boundary result', () => {
  assert.throws(() => {
    validateGeographicLocation(
      property,
      () => BOUNDARY_STATUS.OUTSIDE,
    );
  });
});

test('rejects unavailable boundary', () => {
  assert.throws(() => {
    validateGeographicLocation(
      property,
      () => BOUNDARY_STATUS.BOUNDARY_UNAVAILABLE,
    );
  });
});

test('rejects missing property pin', () => {
  assert.throws(() => {
    validateGeographicLocation({
      ...property,
      latitude: 0,
      longitude: 0,
    });
  });
});

test('matches unchanged verification record', () => {
  assert.equal(
    verificationMatchesProperty(
      verification,
      property,
      'property123',
      'boundary-v1',
      'test-v1',
    ),
    true,
  );
});

test('invalidates changed coordinates', () => {
  assert.equal(
    verificationMatchesProperty(
      verification,
      {
        ...property,
        latitude: 8.49,
      },
      'property123',
      'boundary-v1',
      'test-v1',
    ),
    false,
  );
});

test('invalidates changed address', () => {
  assert.equal(
    verificationMatchesProperty(
      verification,
      {
        ...property,
        location: 'Different Street',
      },
      'property123',
      'boundary-v1',
      'test-v1',
    ),
    false,
  );
});

test('invalidates changed boundary version', () => {
  assert.equal(
    verificationMatchesProperty(
      verification,
      property,
      'property123',
      'boundary-v2',
      'test-v1',
    ),
    false,
  );
});

test('invalidates changed barangay directory version', () => {
  assert.equal(
    verificationMatchesProperty(
      verification,
      property,
      'property123',
      'boundary-v1',
      'test-v2',
    ),
    false,
  );
});

test('verification is disabled by default', () => {
  const config = getLocationVerificationConfig();

  assert.equal(
    config.verificationEnabled,
    false,
  );

  assert.equal(
    config.automaticPublication,
    false,
  );
});

test('disabled verification performs no database writes', async () => {
  const db = {
    collection() {
      throw new Error('Unexpected database access.');
    },

    runTransaction() {
      throw new Error('Unexpected transaction.');
    },
  };

  const service =
    createPropertyLocationVerificationService({
      db,
      serverTimestamp: () => new Date(),
    });

  await assert.rejects(
    service.verifyPropertyLocation({
      uid: 'owner123',
      propertyId: 'property123',
    }),
    {
      code: 'verification_unavailable',
      statusCode: 503,
    },
  );
});
