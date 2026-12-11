import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

import 'package:vrent/features/maps/models/geo_point.dart';

void main() {
  group('GeoPoint', () {
    const davao = GeoPoint(latitude: 7.0731, longitude: 125.6128);

    test('accepts valid coordinates', () {
      expect(davao.isValid, isTrue);
      expect(davao.hasLocation, isTrue);
    });

    test('rejects latitude above 90', () {
      const point = GeoPoint(latitude: 91, longitude: 125);

      expect(point.isValid, isFalse);
    });

    test('rejects latitude below -90', () {
      const point = GeoPoint(latitude: -91, longitude: 125);

      expect(point.isValid, isFalse);
    });

    test('rejects invalid longitude', () {
      const point = GeoPoint(latitude: 7, longitude: 181);

      expect(point.isValid, isFalse);
    });

    test('rejects non-finite coordinates', () {
      const point = GeoPoint(latitude: double.nan, longitude: 125);

      expect(point.isValid, isFalse);
    });

    test('identifies unset location', () {
      const point = GeoPoint(latitude: 0, longitude: 0);

      expect(point.isValid, isTrue);
      expect(point.isUnset, isTrue);
      expect(point.hasLocation, isFalse);
    });

    test('converts to LatLng', () {
      final coordinates = davao.toLatLng();

      expect(coordinates.latitude, 7.0731);
      expect(coordinates.longitude, 125.6128);
    });

    test('creates from LatLng', () {
      final point = GeoPoint.fromLatLng(const LatLng(7.0731, 125.6128));

      expect(point, davao);
    });

    test('serializes coordinates', () {
      expect(davao.toMap(), {'latitude': 7.0731, 'longitude': 125.6128});
    });

    test('deserializes numeric coordinates', () {
      final point = GeoPoint.fromMap({'latitude': 7, 'longitude': 125});

      expect(point.latitude, 7);
      expect(point.longitude, 125);
    });

    test('rejects missing coordinates', () {
      expect(() => GeoPoint.fromMap({}), throwsFormatException);
    });

    test('rejects invalid serialized coordinates', () {
      expect(
        () => GeoPoint.fromMap({'latitude': 100, 'longitude': 125}),
        throwsFormatException,
      );
    });

    test('copies coordinates', () {
      final updated = davao.copyWith(latitude: 8);

      expect(updated.latitude, 8);
      expect(updated.longitude, 125.6128);
    });

    test('formats coordinates', () {
      expect(davao.formattedCoordinates, '7.073100, 125.612800');
    });
  });
}
