
'use strict';

const {
  LOCATION_POLICY,
  isSupportedCity,
  isValidCoordinates,
  isValidPropertyId,
  isVerificationEnabled,
} = require('../config/location-policy.cjs');

const {
  BOUNDARY_STATUS,
  validatePropertyCoordinates,
  getBoundaryStatus,
} = require('./geographic-boundary-service.cjs');

const {
  isBarangayDirectoryReady,
  canonicalBarangayName,
  getBarangayDirectoryStatus,
} = require('./barangay-validation-service.cjs');

class LocationVerificationError extends Error {
  constructor(code, message, statusCode = 400) {
    super(message);

    this.name = 'LocationVerificationError';

    this.code = code;

    this.statusCode = statusCode;
  }
}

function requireAuthenticatedUid(uid) {
  if (
    typeof uid !== 'string' ||
    uid.trim().length === 0 ||
    uid.length > 128 ||
    uid.includes('/')
  ) {
    throw new LocationVerificationError(
      'authentication_required',
      'Authentication is required.',
      401,
    );
  }
}

function requirePropertyId(propertyId) {
  if (!isValidPropertyId(propertyId)) {
    throw new LocationVerificationError(
      'invalid_property_id',
      'Invalid property ID.',
      400,
    );
  }
}

function validateOwnerAccount(account) {
  if (!account || typeof account !== 'object') {
    throw new LocationVerificationError(
      'account_not_found',
      'Owner account not found.',
      403,
    );
  }

  if (account.role !== 'owner') {
    throw new LocationVerificationError(
      'owner_required',
      'An owner account is required.',
      403,
    );
  }

  if (account.isSuspended !== false) {
    throw new LocationVerificationError(
      'account_inactive',
      'An active owner account is required.',
      403,
    );
  }

  if (account.isVerified !== true) {
    throw new LocationVerificationError(
      'verified_owner_required',
      'Your owner account must be verified.',
      403,
    );
  }
}

function validatePropertyOwnership(property, uid) {
  if (!property || typeof property !== 'object') {
    throw new LocationVerificationError(
      'property_not_found',
      'Property not found.',
      404,
    );
  }

  if (property.ownerId !== uid) {
    throw new LocationVerificationError(
      'permission_denied',
      'You cannot verify another owner\'s property.',
      403,
    );
  }

  if (property.isRestricted === true) {
    throw new LocationVerificationError(
      'property_restricted',
      'Restricted properties cannot be verified.',
      403,
    );
  }
}

function validateAddress(
  property,
  resolveBarangay = canonicalBarangayName,
) {
  if (!isSupportedCity(property.city)) {
    throw new LocationVerificationError(
      'unsupported_city',
      'VRent only supports Oroquieta City.',
      422,
    );
  }

  // Firestore requires the canonical city name.
  if (property.city !== LOCATION_POLICY.serviceArea.city) {
    throw new LocationVerificationError(
      'noncanonical_city',
      'Update the property city to Oroquieta City.',
      422,
    );
  }

  const barangay = resolveBarangay(property.barangay);

  if (!barangay) {
    throw new LocationVerificationError(
      'invalid_barangay',
      'Select a valid Oroquieta City barangay.',
      422,
    );
  }

  if (property.barangay !== barangay) {
    throw new LocationVerificationError(
      'noncanonical_barangay',
      'Update the property barangay before verification.',
      422,
    );
  }

  const address = property.location;

  if (
    typeof address !== 'string' ||
    address.trim().length === 0 ||
    address.length >
      LOCATION_POLICY.limits.maximumAddressLength ||
    address !== address.trim()
  ) {
    throw new LocationVerificationError(
      'invalid_address',
      'Enter a valid property address.',
      422,
    );
  }

  return {
    city: property.city,
    barangay,
    location: address,
  };
}

function validateGeographicLocation(
  property,
  validateBoundary = validatePropertyCoordinates,
) {
  const latitude = property.latitude;

  const longitude = property.longitude;

  if (!isValidCoordinates(latitude, longitude)) {
    throw new LocationVerificationError(
      'invalid_coordinates',
      'Pin your property on the map first.',
      422,
    );
  }

  const result = validateBoundary(
    latitude,
    longitude,
  );

  if (result === BOUNDARY_STATUS.OUTSIDE) {
    throw new LocationVerificationError(
      'outside_service_area',
      'The property is outside Oroquieta City.',
      422,
    );
  }

  if (result !== BOUNDARY_STATUS.INSIDE) {
    throw new LocationVerificationError(
      'boundary_unavailable',
      'Geographic verification is unavailable.',
      503,
    );
  }

  return {
    latitude,
    longitude,
  };
}

function getLocationVerificationConfig() {
  const boundary = getBoundaryStatus();

  const barangays = getBarangayDirectoryStatus();

  return {
    city: LOCATION_POLICY.serviceArea.city,

    province: LOCATION_POLICY.serviceArea.province,

    country: LOCATION_POLICY.serviceArea.country,

    verificationEnabled:
      isVerificationEnabled() &&
      boundary.ready &&
      barangays.ready,

    boundaryReady: boundary.ready,

    barangayDirectoryReady: barangays.ready,

    boundaryVersion: boundary.boundaryVersion,

    barangayDirectoryVersion: barangays.version,

    automaticPublication: false,
  };
}

function verificationMatchesProperty(
  verification,
  property,
  propertyId,
  boundaryVersion,
  barangayDirectoryVersion,
) {
  if (!verification || !property) {
    return false;
  }

  return (
    verification.status === 'verified' &&
    verification.propertyId === propertyId &&
    verification.ownerId === property.ownerId &&
    verification.city === property.city &&
    verification.barangay === property.barangay &&
    verification.location === property.location &&
    verification.latitude === property.latitude &&
    verification.longitude === property.longitude &&
    verification.boundaryVersion === boundaryVersion &&
    verification.barangayDirectoryVersion ===
      barangayDirectoryVersion
  );
}

function createPropertyLocationVerificationService({
  db,
  serverTimestamp,
}) {
  if (
    !db ||
    typeof db.collection !== 'function' ||
    typeof db.runTransaction !== 'function'
  ) {
    throw new Error('Firestore instance is required.');
  }

  if (typeof serverTimestamp !== 'function') {
    throw new Error('Server timestamp function is required.');
  }

  const collectionName =
    LOCATION_POLICY.verification.collection;

  async function verifyPropertyLocation({
    uid,
    propertyId,
  }) {
    requireAuthenticatedUid(uid);

    requirePropertyId(propertyId);

    const config = getLocationVerificationConfig();

    if (!config.verificationEnabled) {
      throw new LocationVerificationError(
        'verification_unavailable',
        'Property location verification is not yet available.',
        503,
      );
    }

    const userRef = db.collection('users').doc(uid);

    const propertyRef =
      db.collection('rooms').doc(propertyId);

    const verificationRef =
      db.collection(collectionName).doc(propertyId);

    return db.runTransaction(async (transaction) => {
      // Complete all reads before writing.

      const userSnapshot =
        await transaction.get(userRef);

      const propertySnapshot =
        await transaction.get(propertyRef);

      const verificationSnapshot =
        await transaction.get(verificationRef);

      const account = userSnapshot.exists
        ? userSnapshot.data()
        : null;

      const property = propertySnapshot.exists
        ? propertySnapshot.data()
        : null;

      validateOwnerAccount(account);

      validatePropertyOwnership(property, uid);

      const address = validateAddress(property);

      const coordinates =
        validateGeographicLocation(property);

      const previous = verificationSnapshot.exists
        ? verificationSnapshot.data()
        : null;

      if (
        verificationMatchesProperty(
          previous,
          property,
          propertyId,
          config.boundaryVersion,
          config.barangayDirectoryVersion,
        )
      ) {
        return {
          propertyId,
          status: 'verified',
          alreadyVerified: true,
          boundaryVersion: config.boundaryVersion,
          published: property.isPublished === true,
        };
      }

      const record = {
        propertyId,

        ownerId: uid,

        city: address.city,

        barangay: address.barangay,

        location: address.location,

        latitude: coordinates.latitude,

        longitude: coordinates.longitude,

        status: 'verified',

        boundaryVersion: config.boundaryVersion,

        barangayDirectoryVersion:
          config.barangayDirectoryVersion,

        verifiedAt: serverTimestamp(),
      };

      transaction.set(
        verificationRef,
        record,
      );

      // Never modify isPublished here.

      return {
        propertyId,

        status: 'verified',

        alreadyVerified: false,

        boundaryVersion: config.boundaryVersion,

        published: property.isPublished === true,
      };
    });
  }

  async function getPropertyLocationStatus({
    uid,
    propertyId,
  }) {
    requireAuthenticatedUid(uid);

    requirePropertyId(propertyId);

    const userRef = db.collection('users').doc(uid);

    const propertyRef =
      db.collection('rooms').doc(propertyId);

    const verificationRef =
      db.collection(collectionName).doc(propertyId);

    return db.runTransaction(async (transaction) => {
      const userSnapshot =
        await transaction.get(userRef);

      const propertySnapshot =
        await transaction.get(propertyRef);

      const verificationSnapshot =
        await transaction.get(verificationRef);

      const account = userSnapshot.exists
        ? userSnapshot.data()
        : null;

      const property = propertySnapshot.exists
        ? propertySnapshot.data()
        : null;

      validateOwnerAccount(account);

      validatePropertyOwnership(property, uid);

      const config = getLocationVerificationConfig();

      const verification = verificationSnapshot.exists
        ? verificationSnapshot.data()
        : null;

      const matches = verificationMatchesProperty(
        verification,
        property,
        propertyId,
        config.boundaryVersion,
        config.barangayDirectoryVersion,
      );

      let status = 'not_verified';

      if (!config.verificationEnabled) {
        status = 'verification_unavailable';
      } else if (matches) {
        status = 'verified';
      } else if (verification) {
        status = 'verification_outdated';
      }

      return {
        propertyId,

        status,

        verified: status === 'verified',

        verificationEnabled:
          config.verificationEnabled,

        published: property.isPublished === true,

        boundaryVersion: config.boundaryVersion,
      };
    });
  }

  return Object.freeze({
    verifyPropertyLocation,

    getPropertyLocationStatus,

    getLocationVerificationConfig,
  });
}

module.exports = {
  LocationVerificationError,

  requireAuthenticatedUid,

  requirePropertyId,

  validateOwnerAccount,

  validatePropertyOwnership,

  validateAddress,

  validateGeographicLocation,

  verificationMatchesProperty,

  getLocationVerificationConfig,

  createPropertyLocationVerificationService,
};
