import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/config/service_area_config.dart';

void main() {
  group('ServiceAreaConfig', () {
    test('supports Oroquieta City', () {
      expect(ServiceAreaConfig.isSupportedCity('Oroquieta City'), isTrue);
    });

    test('supports short city name', () {
      expect(ServiceAreaConfig.isSupportedCity('Oroquieta'), isTrue);
    });

    test('supports official city name variation', () {
      expect(ServiceAreaConfig.isSupportedCity('City of Oroquieta'), isTrue);
    });

    test('ignores case and extra spaces', () {
      expect(ServiceAreaConfig.isSupportedCity('  OROQUIETA   CITY  '), isTrue);
    });

    test('rejects Ozamiz City', () {
      expect(ServiceAreaConfig.isSupportedCity('Ozamiz City'), isFalse);
    });

    test('rejects Tangub City', () {
      expect(ServiceAreaConfig.isSupportedCity('Tangub City'), isFalse);
    });

    test('rejects Aloran', () {
      expect(ServiceAreaConfig.isSupportedCity('Aloran'), isFalse);
    });

    test('rejects empty city', () {
      expect(ServiceAreaConfig.isSupportedCity(''), isFalse);
    });

    test('rejects province without city', () {
      expect(ServiceAreaConfig.isSupportedCity('Misamis Occidental'), isFalse);
    });

    test('normalizes supported city', () {
      expect(ServiceAreaConfig.normalizeCity('oroquieta'), 'Oroquieta City');
    });

    test('throws for unsupported city', () {
      expect(
        () => ServiceAreaConfig.normalizeCity('Ozamiz City'),
        throwsFormatException,
      );
    });

    test('has valid center coordinates', () {
      expect(ServiceAreaConfig.center.hasLocation, isTrue);
    });

    test('formats complete address', () {
      expect(
        ServiceAreaConfig.formatAddress(
          street: 'Sample Street',
          barangay: 'Poblacion I',
        ),
        'Sample Street, Poblacion I, '
        'Oroquieta City, Misamis Occidental, Philippines',
      );
    });

    test('formats address without street', () {
      expect(
        ServiceAreaConfig.formatAddress(barangay: 'Poblacion II'),
        'Poblacion II, Oroquieta City, '
        'Misamis Occidental, Philippines',
      );
    });

    test('service area restriction is enabled', () {
      expect(ServiceAreaConfig.restrictToServiceArea, isTrue);
    });
  });
}
