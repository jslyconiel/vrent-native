
'use strict';

const test = require('node:test');

const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const {
  normalizeCity,
  isSupportedCity,
  isValidCoordinates,
  isValidPropertyId,
  isVerificationEnabled,
} = require('../src/config/location-policy.cjs');

const {
  BOUNDARY_STATUS,
  createBoundaryValidator,
  validatePropertyCoordinates,
  getBoundaryStatus,
} = require(
  '../src/services/geographic-boundary-service.cjs',
);

// Fictional test polygon.
// NOT the actual Oroquieta municipal boundary.

const polygon = {
  type: 'Polygon',
  coordinates: [
    [
      [123, 8],
      [124, 8],
      [124, 9],
      [123, 9],
      [123, 8],
    ],
  ],
};

const validator = createBoundaryValidator(polygon);

test('accepts Oroquieta City', () => {
  assert.equal(isSupportedCity('Oroquieta City'), true);
});

test('normalizes Oroquieta alias', () => {
  assert.equal(normalizeCity('oroquieta'), 'Oroquieta City');
});

test('normalizes whitespace and case', () => {
  assert.equal(
    normalizeCity('  OROQUIETA   CITY  '),
    'Oroquieta City',
  );
});

test('accepts City of Oroquieta alias', () => {
  assert.equal(
    normalizeCity('City of Oroquieta'),
    'Oroquieta City',
  );
});

test('rejects Ozamiz City', () => {
  assert.equal(isSupportedCity('Ozamiz City'), false);
});

test('rejects Aloran', () => {
  assert.equal(isSupportedCity('Aloran'), false);
});

test('rejects Lopez Jaena', () => {
  assert.equal(isSupportedCity('Lopez Jaena'), false);
});

test('rejects missing city', () => {
  assert.equal(normalizeCity(null), null);
});

test('accepts valid coordinates', () => {
  assert.equal(isValidCoordinates(8.48, 123.80), true);
});

test('rejects zero coordinate pair', () => {
  assert.equal(isValidCoordinates(0, 0), false);
});

test('rejects invalid latitude', () => {
  assert.equal(isValidCoordinates(91, 123), false);
});

test('rejects invalid longitude', () => {
  assert.equal(isValidCoordinates(8, 181), false);
});

test('rejects NaN coordinates', () => {
  assert.equal(isValidCoordinates(NaN, 123), false);
});

test('rejects infinite coordinates', () => {
  assert.equal(isValidCoordinates(8, Infinity), false);
});

test('rejects coordinate strings', () => {
  assert.equal(isValidCoordinates('8', '123'), false);
});

test('accepts valid property ID', () => {
  assert.equal(isValidPropertyId('property_123'), true);
});

test('rejects path traversal property ID', () => {
  assert.equal(isValidPropertyId('../property'), false);
});

test('rejects empty property ID', () => {
  assert.equal(isValidPropertyId(''), false);
});

test('detects point inside polygon', () => {
  assert.equal(
    validator.validate(8.5, 123.5),
    BOUNDARY_STATUS.INSIDE,
  );
});

test('detects point outside polygon', () => {
  assert.equal(
    validator.validate(10, 125),
    BOUNDARY_STATUS.OUTSIDE,
  );
});

test('rejects point on polygon boundary', () => {
  assert.equal(
    validator.validate(8, 123.5),
    BOUNDARY_STATUS.OUTSIDE,
  );
});

test('rejects point on polygon vertex', () => {
  assert.equal(
    validator.validate(8, 123),
    BOUNDARY_STATUS.OUTSIDE,
  );
});

test('rejects invalid point before polygon check', () => {
  assert.equal(
    validator.validate(100, 123),
    BOUNDARY_STATUS.INVALID_COORDINATES,
  );
});

test('supports empty feature collection safely', () => {
  const empty = createBoundaryValidator({
    type: 'FeatureCollection',
    features: [],
  });

  assert.equal(empty.isReady, false);

  assert.equal(
    empty.validate(8.5, 123.5),
    BOUNDARY_STATUS.BOUNDARY_UNAVAILABLE,
  );
});

test('rejects unclosed polygon', () => {
  assert.throws(() => {
    createBoundaryValidator({
      type: 'Polygon',
      coordinates: [
        [
          [123, 8],
          [124, 8],
          [124, 9],
          [123, 9],
        ],
      ],
    });
  });
});

test('rejects unsupported geometry', () => {
  assert.throws(() => {
    createBoundaryValidator({
      type: 'Point',
      coordinates: [123, 8],
    });
  });
});

test('supports multipolygon geometry', () => {
  const multi = createBoundaryValidator({
    type: 'MultiPolygon',
    coordinates: [
      polygon.coordinates,
      [
        [
          [125, 10],
          [126, 10],
          [126, 11],
          [125, 11],
          [125, 10],
        ],
      ],
    ],
  });

  assert.equal(multi.polygonCount, 2);

  assert.equal(
    multi.validate(10.5, 125.5),
    BOUNDARY_STATUS.INSIDE,
  );
});

test('rejects points inside polygon holes', () => {
  const withHole = createBoundaryValidator({
    type: 'Polygon',
    coordinates: [
      polygon.coordinates[0],
      [
        [123.4, 8.4],
        [123.6, 8.4],
        [123.6, 8.6],
        [123.4, 8.6],
        [123.4, 8.4],
      ],
    ],
  });

  assert.equal(
    withHole.validate(8.5, 123.5),
    BOUNDARY_STATUS.OUTSIDE,
  );

  assert.equal(
    withHole.validate(8.2, 123.2),
    BOUNDARY_STATUS.INSIDE,
  );
});

test('bundled Oroquieta boundary accepts a central city coordinate', () => {
  const geojson = JSON.parse(
    fs.readFileSync(
      path.join(__dirname, '..', 'src', 'data', 'oroquieta-boundary.geojson'),
      'utf8',
    ),
  );
  const oroquieta = createBoundaryValidator(geojson);

  assert.equal(
    oroquieta.validate(8.485, 123.805),
    BOUNDARY_STATUS.INSIDE,
  );
});

test('bundled Oroquieta boundary rejects Ozamiz City', () => {
  const geojson = JSON.parse(
    fs.readFileSync(
      path.join(__dirname, '..', 'src', 'data', 'oroquieta-boundary.geojson'),
      'utf8',
    ),
  );
  const oroquieta = createBoundaryValidator(geojson);

  assert.equal(
    oroquieta.validate(8.146, 123.840),
    BOUNDARY_STATUS.OUTSIDE,
  );
});

test('verification remains disabled by default', () => {
  assert.equal(isVerificationEnabled(), false);
});

test('production boundary fails closed', () => {
  assert.equal(
    validatePropertyCoordinates(8.48, 123.80),
    BOUNDARY_STATUS.BOUNDARY_UNAVAILABLE,
  );
});

test('boundary status reports unavailable data', () => {
  const status = getBoundaryStatus();

  assert.equal(status.ready, false);
  assert.equal(status.polygonCount, 0);
  assert.equal(status.city, 'Oroquieta City');
});
