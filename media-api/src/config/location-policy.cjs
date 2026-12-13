
'use strict';

const path = require('node:path');

const LOCATION_POLICY = Object.freeze({
  serviceArea: Object.freeze({
    city: 'Oroquieta City',
    province: 'Misamis Occidental',
    region: 'Northern Mindanao',
    country: 'Philippines',
    countryCode: 'PH',
    postalCode: '7207',
    timeZone: 'Asia/Manila',

    center: Object.freeze({
      latitude: 8.4859,
      longitude: 123.8078,
    }),
  }),

  verification: Object.freeze({
    enabled: process.env.LOCATION_VERIFICATION_ENABLED === 'true',

    boundaryDataVerified: true,

    boundaryVersion: 'oroquieta-2026-v1',

    boundarySource: 'Philippines City Municipality Administrative Boundary - RP104209000',

    boundaryFile: path.resolve(
      __dirname,
      '../data/oroquieta-boundary.geojson',
    ),

    collection: 'property_location_verifications',

    requireVerifiedOwner: true,

    requirePropertyOwnership: true,

    requireValidBarangay: true,

    requireValidCoordinates: true,

    requireMunicipalBoundary: true,

    allowAutomaticPublication: false,
  }),

  limits: Object.freeze({
    maximumAddressLength: 250,
    maximumBarangayLength: 100,
    maximumPropertyIdLength: 128,
    maximumBoundaryFileBytes: 10 * 1024 * 1024,
  }),
});

function normalizeCity(value) {
  if (typeof value !== 'string') {
    return null;
  }

  const normalized = value
    .trim()
    .toLowerCase()
    .replace(/\s+/g, ' ');

  const supportedNames = [
    'oroquieta',
    'oroquieta city',
    'city of oroquieta',
  ];

  return supportedNames.includes(normalized)
    ? LOCATION_POLICY.serviceArea.city
    : null;
}

function isSupportedCity(value) {
  return normalizeCity(value) !== null;
}

function isValidCoordinates(latitude, longitude) {
  return (
    typeof latitude === 'number' &&
    typeof longitude === 'number' &&
    Number.isFinite(latitude) &&
    Number.isFinite(longitude) &&
    latitude >= -90 &&
    latitude <= 90 &&
    longitude >= -180 &&
    longitude <= 180 &&
    !(latitude === 0 && longitude === 0)
  );
}

function isValidPropertyId(value) {
  return (
    typeof value === 'string' &&
    value.length > 0 &&
    value.length <=
      LOCATION_POLICY.limits.maximumPropertyIdLength &&
    /^[A-Za-z0-9_-]+$/.test(value)
  );
}

function isVerificationEnabled() {
  const verification = LOCATION_POLICY.verification;

  return (
    verification.enabled === true &&
    verification.boundaryDataVerified === true &&
    verification.boundaryVersion.trim().length > 0 &&
    verification.boundarySource.trim().length > 0
  );
}

module.exports = {
  LOCATION_POLICY,
  normalizeCity,
  isSupportedCity,
  isValidCoordinates,
  isValidPropertyId,
  isVerificationEnabled,
};

