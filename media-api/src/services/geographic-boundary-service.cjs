
'use strict';

const fs = require('node:fs');

const {
  LOCATION_POLICY,
  isValidCoordinates,
  isVerificationEnabled,
} = require('../config/location-policy.cjs');

const BOUNDARY_STATUS = Object.freeze({
  INSIDE: 'inside',
  OUTSIDE: 'outside',
  INVALID_COORDINATES: 'invalid_coordinates',
  BOUNDARY_UNAVAILABLE: 'boundary_unavailable',
});

const EPSILON = 1e-10;

function isValidPosition(position) {
  return (
    Array.isArray(position) &&
    position.length >= 2 &&
    typeof position[0] === 'number' &&
    typeof position[1] === 'number' &&
    Number.isFinite(position[0]) &&
    Number.isFinite(position[1]) &&
    position[0] >= -180 &&
    position[0] <= 180 &&
    position[1] >= -90 &&
    position[1] <= 90
  );
}

function isValidRing(ring) {
  if (!Array.isArray(ring) || ring.length < 4) {
    return false;
  }

  if (!ring.every(isValidPosition)) {
    return false;
  }

  const first = ring[0];
  const last = ring[ring.length - 1];

  if (first[0] !== last[0] || first[1] !== last[1]) {
    return false;
  }

  let area = 0;

  for (let index = 0; index < ring.length - 1; index++) {
    const current = ring[index];
    const next = ring[index + 1];

    area +=
      current[0] * next[1] -
      next[0] * current[1];
  }

  return Number.isFinite(area) &&
    Math.abs(area) > EPSILON;
}

function isValidPolygon(polygon) {
  return (
    Array.isArray(polygon) &&
    polygon.length > 0 &&
    polygon.every(isValidRing)
  );
}

function extractPolygons(geojson) {
  if (!geojson || typeof geojson !== 'object') {
    throw new Error('Invalid GeoJSON boundary.');
  }

  const polygons = [];

  function visit(item) {
    if (!item || typeof item !== 'object') {
      throw new Error('Invalid GeoJSON item.');
    }

    switch (item.type) {
      case 'FeatureCollection':
        if (!Array.isArray(item.features)) {
          throw new Error('Invalid feature collection.');
        }

        item.features.forEach(visit);
        break;

      case 'Feature':
        visit(item.geometry);
        break;

      case 'Polygon':
        if (!isValidPolygon(item.coordinates)) {
          throw new Error('Invalid boundary polygon.');
        }

        polygons.push(item.coordinates);
        break;

      case 'MultiPolygon':
        if (
          !Array.isArray(item.coordinates) ||
          item.coordinates.length === 0
        ) {
          throw new Error('Invalid multipolygon.');
        }

        for (const polygon of item.coordinates) {
          if (!isValidPolygon(polygon)) {
            throw new Error('Invalid boundary polygon.');
          }

          polygons.push(polygon);
        }

        break;

      default:
        throw new Error(
          `Unsupported GeoJSON type: ${item.type}`,
        );
    }
  }

  visit(geojson);

  return polygons;
}

function pointOnSegment(point, start, end) {
  const dx = end[0] - start[0];
  const dy = end[1] - start[1];

  const px = point[0] - start[0];
  const py = point[1] - start[1];

  const lengthSquared = dx * dx + dy * dy;

  if (lengthSquared === 0) {
    return Math.hypot(px, py) <= EPSILON;
  }

  const projection = (px * dx + py * dy) / lengthSquared;

  if (projection < 0 || projection > 1) {
    return false;
  }

  const nearestX = start[0] + projection * dx;
  const nearestY = start[1] + projection * dy;

  return Math.hypot(
    point[0] - nearestX,
    point[1] - nearestY,
  ) <= EPSILON;
}

function classifyPointInRing(point, ring) {
  let inside = false;

  for (let index = 0; index < ring.length - 1; index++) {
    const start = ring[index];
    const end = ring[index + 1];

    if (pointOnSegment(point, start, end)) {
      return 'boundary';
    }

    const intersects =
      (start[1] > point[1]) !==
        (end[1] > point[1]) &&
      point[0] <
        ((end[0] - start[0]) *
          (point[1] - start[1])) /
          (end[1] - start[1]) +
          start[0];

    if (intersects) {
      inside = !inside;
    }
  }

  return inside ? 'inside' : 'outside';
}

function pointInPolygon(point, polygon) {
  const exterior = classifyPointInRing(
    point,
    polygon[0],
  );

  if (exterior === 'outside') {
    return false;
  }

  // Reject ambiguous exterior boundary locations.
  if (exterior === 'boundary') {
    return false;
  }

  // Interior rings represent excluded areas or holes.
  for (let index = 1; index < polygon.length; index++) {
    const hole = classifyPointInRing(
      point,
      polygon[index],
    );

    if (hole !== 'outside') {
      return false;
    }
  }

  return true;
}

function createBoundaryValidator(geojson) {
  const polygons = extractPolygons(geojson);

  return Object.freeze({
    isReady: polygons.length > 0,

    polygonCount: polygons.length,

    validate(latitude, longitude) {
      if (!isValidCoordinates(latitude, longitude)) {
        return BOUNDARY_STATUS.INVALID_COORDINATES;
      }

      if (polygons.length === 0) {
        return BOUNDARY_STATUS.BOUNDARY_UNAVAILABLE;
      }

      // GeoJSON uses longitude first, latitude second.
      const point = [longitude, latitude];

      const inside = polygons.some(
        (polygon) => pointInPolygon(point, polygon),
      );

      return inside
        ? BOUNDARY_STATUS.INSIDE
        : BOUNDARY_STATUS.OUTSIDE;
    },
  });
}

function loadConfiguredBoundary() {
  if (!isVerificationEnabled()) {
    return null;
  }

  const file = LOCATION_POLICY.verification.boundaryFile;

  try {
    const stat = fs.statSync(file);

    if (
      !stat.isFile() ||
      stat.size >
        LOCATION_POLICY.limits.maximumBoundaryFileBytes
    ) {
      return null;
    }

    const content = fs.readFileSync(file, 'utf8');

    const geojson = JSON.parse(content);

    const validator = createBoundaryValidator(geojson);

    return validator.isReady ? validator : null;
  } catch {
    return null;
  }
}

const configuredBoundary = loadConfiguredBoundary();

function validatePropertyCoordinates(latitude, longitude) {
  if (!isValidCoordinates(latitude, longitude)) {
    return BOUNDARY_STATUS.INVALID_COORDINATES;
  }

  if (!configuredBoundary) {
    return BOUNDARY_STATUS.BOUNDARY_UNAVAILABLE;
  }

  return configuredBoundary.validate(
    latitude,
    longitude,
  );
}

function getBoundaryStatus() {
  return {
    ready: configuredBoundary?.isReady === true,

    polygonCount:
      configuredBoundary?.polygonCount ?? 0,

    city: LOCATION_POLICY.serviceArea.city,

    boundaryVersion:
      LOCATION_POLICY.verification.boundaryVersion,

    boundarySource:
      LOCATION_POLICY.verification.boundarySource,
  };
}

module.exports = {
  BOUNDARY_STATUS,
  extractPolygons,
  createBoundaryValidator,
  validatePropertyCoordinates,
  getBoundaryStatus,
};
