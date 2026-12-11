import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/services/property_location_policy.dart';

void main() {
  const policy = PropertyLocationPolicy();

  const point = GeoPoint(latitude: 8.4859, longitude: 123.8078);

  group('PropertyLocationPolicy', () {
    test('accepts supported address', () {
      expect(
        policy.validateAddress(
          city: 'Oroquieta City',
          barangay: 'Mobod',
          street: 'Sample Street',
        ),
        isNull,
      );
    });

    test('rejects Ozamiz City', () {
      expect(
        policy.validateAddress(
          city: 'Ozamiz City',
          barangay: 'Mobod',
          street: 'Sample Street',
        ),
        isNotNull,
      );
    });

    test('rejects Aloran', () {
      expect(
        policy.validateAddress(
          city: 'Aloran',
          barangay: 'Mobod',
          street: 'Sample Street',
        ),
        isNotNull,
      );
    });

    test('rejects unsupported barangay', () {
      expect(
        policy.validateAddress(
          city: 'Oroquieta City',
          barangay: 'Unknown',
          street: 'Sample Street',
        ),
        isNotNull,
      );
    });

    test('rejects missing street address', () {
      expect(
        policy.validateAddress(
          city: 'Oroquieta City',
          barangay: 'Mobod',
          street: '',
        ),
        isNotNull,
      );
    });

    test('accepts valid coordinates', () {
      expect(policy.validateCoordinates(point), isNull);
    });

    test('rejects missing required coordinates', () {
      expect(policy.validateCoordinates(null), isNotNull);
    });

    test('allows missing optional coordinates', () {
      expect(policy.validateCoordinates(null, required: false), isNull);
    });

    test('rejects invalid latitude', () {
      expect(
        policy.validateCoordinates(
          const GeoPoint(latitude: 100, longitude: 123.8078),
        ),
        isNotNull,
      );
    });

    test('normalizes city name', () {
      expect(policy.normalizeCity('oroquieta'), 'Oroquieta City');
    });

    test('normalizes barangay name', () {
      expect(policy.normalizeBarangay('Brgy. Mobod'), 'Mobod');
    });

    test('formats complete address', () {
      expect(
        policy.formatAddress(street: 'Sample Street', barangay: 'Mobod'),
        'Sample Street, Mobod, Oroquieta City, '
        'Misamis Occidental, 7207, Philippines',
      );
    });

    test('rejects publication without map pin', () {
      expect(
        policy.validatePublication(
          city: 'Oroquieta City',
          barangay: 'Mobod',
          street: 'Sample Street',
          point: null,
        ),
        isNotNull,
      );
    });

    test('boundary verification remains unavailable', () {
      expect(policy.geographicVerificationReady, isFalse);
    });

    test('rejects publication with unverified boundary', () {
      expect(
        policy.validatePublication(
          city: 'Oroquieta City',
          barangay: 'Mobod',
          street: 'Sample Street',
          point: point,
        ),
        contains('boundary verification'),
      );
    });
  });
}
