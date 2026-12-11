
'use strict';

const directory = require('../data/oroquieta-barangays.json');

function normalizeBarangayName(value) {
  if (typeof value !== 'string') {
    return '';
  }

  return value
    .trim()
    .toLowerCase()
    .replace(/^(barangay|brgy\.?)\s+/i, '')
    .replace(/\s+/g, ' ');
}

function createBarangayDirectory(data) {
  if (!data || typeof data !== 'object') {
    throw new Error('Invalid barangay directory.');
  }

  const entries = new Map();

  if (!Array.isArray(data.barangays)) {
    throw new Error('Invalid barangay entries.');
  }

  for (const name of data.barangays) {
    if (
      typeof name !== 'string' ||
      name.trim().length === 0 ||
      name.length > 100
    ) {
      throw new Error('Invalid barangay name.');
    }

    const canonical = name.trim();

    const key = normalizeBarangayName(canonical);

    if (!key || entries.has(key)) {
      throw new Error('Duplicate or invalid barangay.');
    }

    entries.set(key, canonical);
  }

  const ready =
    data.verified === true &&
    data.city === 'Oroquieta City' &&
    data.province === 'Misamis Occidental' &&
    data.country === 'Philippines' &&
    typeof data.source === 'string' &&
    data.source.trim().length > 0 &&
    typeof data.version === 'string' &&
    data.version.trim().length > 0 &&
    entries.size > 0;

  return Object.freeze({
    isReady: ready,

    count: entries.size,

    version: ready ? data.version : '',

    canonicalName(value) {
      if (!ready) {
        return null;
      }

      return entries.get(
        normalizeBarangayName(value),
      ) ?? null;
    },

    isValid(value) {
      return (
        ready &&
        entries.has(normalizeBarangayName(value))
      );
    },

    getNames() {
      return ready
        ? [...entries.values()].sort()
        : [];
    },
  });
}

const configuredDirectory =
  createBarangayDirectory(directory);

function isBarangayDirectoryReady() {
  return configuredDirectory.isReady;
}

function canonicalBarangayName(value) {
  return configuredDirectory.canonicalName(value);
}

function isValidBarangay(value) {
  return configuredDirectory.isValid(value);
}

function getBarangayDirectoryStatus() {
  return {
    ready: configuredDirectory.isReady,
    count: configuredDirectory.count,
    version: configuredDirectory.version,
  };
}

module.exports = {
  normalizeBarangayName,
  createBarangayDirectory,
  isBarangayDirectoryReady,
  canonicalBarangayName,
  isValidBarangay,
  getBarangayDirectoryStatus,
};
