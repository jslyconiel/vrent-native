import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/services/city_boundary_validator.dart';
import 'package:vrent/features/maps/data/oroquieta_city_boundary.dart';

void main() {
  final validator = CityBoundaryValidator(
    polygons: const [
      [
        GeoPoint(latitude: 8.40, longitude: 123.70),
        GeoPoint(latitude: 8.40, longitude: 123.80),
        GeoPoint(latitude: 8.50, longitude: 123.80),
        GeoPoint(latitude: 8.50, longitude: 123.70),
      ],
    ],
  );

  group('CityBoundaryValidator', () {
    test('valid polygon is ready', () {
      expect(validator.isReady, isTrue);
    });

    test('accepts point inside polygon', () {
      expect(
        validator.validate(const GeoPoint(latitude: 8.45, longitude: 123.75)),
        CityBoundaryStatus.inside,
      );
    });

    test('rejects point outside polygon', () {
      expect(
        validator.validate(const GeoPoint(latitude: 8.60, longitude: 123.90)),
        CityBoundaryStatus.outside,
      );
    });

    test('accepts point on boundary edge', () {
      expect(
        validator.contains(const GeoPoint(latitude: 8.40, longitude: 123.75)),
        isTrue,
      );
    });

    test('accepts point on boundary vertex', () {
      expect(
        validator.contains(const GeoPoint(latitude: 8.40, longitude: 123.70)),
        isTrue,
      );
    });

    test('rejects invalid latitude', () {
      expect(
        validator.validate(const GeoPoint(latitude: 100, longitude: 123.75)),
        CityBoundaryStatus.invalidCoordinates,
      );
    });

    test('rejects unset coordinates', () {
      expect(
        validator.validate(const GeoPoint(latitude: 0, longitude: 0)),
        CityBoundaryStatus.invalidCoordinates,
      );
    });

    test('handles missing boundary data', () {
      final empty = CityBoundaryValidator(polygons: []);

      expect(
        empty.validate(const GeoPoint(latitude: 8.45, longitude: 123.75)),
        CityBoundaryStatus.boundaryUnavailable,
      );
    });

    test('rejects polygon with fewer than three points', () {
      final invalid = CityBoundaryValidator(
        polygons: const [
          [
            GeoPoint(latitude: 8.40, longitude: 123.70),
            GeoPoint(latitude: 8.50, longitude: 123.80),
          ],
        ],
      );

      expect(invalid.isReady, isFalse);
    });

    test('rejects zero-area polygon', () {
      final invalid = CityBoundaryValidator(
        polygons: const [
          [
            GeoPoint(latitude: 8.40, longitude: 123.70),
            GeoPoint(latitude: 8.45, longitude: 123.70),
            GeoPoint(latitude: 8.50, longitude: 123.70),
          ],
        ],
      );

      expect(invalid.isReady, isFalse);
    });

    test('unavailable boundary does not accept coordinates', () {
      final empty = CityBoundaryValidator(polygons: []);

      expect(
        empty.contains(const GeoPoint(latitude: 8.45, longitude: 123.75)),
        isFalse,
      );
    });
  });

  group('OroquietaCityBoundary', () {
    test('unverified boundary remains disabled', () {
      expect(OroquietaCityBoundary.boundaryDataVerified, isFalse);

      expect(OroquietaCityBoundary.isReady, isFalse);
    });

    test('does not approve unverified geographic location', () {
      expect(
        OroquietaCityBoundary.validate(
          const GeoPoint(latitude: 8.4859, longitude: 123.8078),
        ),
        CityBoundaryStatus.boundaryUnavailable,
      );
    });
  });
}
