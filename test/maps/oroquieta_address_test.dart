import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/data/oroquieta_barangays.dart';
import 'package:vrent/features/maps/services/property_address_validator.dart';

void main() {
  const validator = PropertyAddressValidator();

  group('OroquietaBarangays', () {
    test('contains exactly 47 barangays', () {
      expect(OroquietaBarangays.totalCount, 47);
    });

    test('contains unique barangay names', () {
      expect(OroquietaBarangays.names.toSet().length, 47);
    });

    test('accepts Mobod', () {
      expect(OroquietaBarangays.isValid('Mobod'), isTrue);
    });

    test('ignores letter case', () {
      expect(OroquietaBarangays.isValid('MOBOD'), isTrue);
    });

    test('ignores extra spaces', () {
      expect(OroquietaBarangays.isValid('  Mobod  '), isTrue);
    });

    test('accepts barangay prefix', () {
      expect(OroquietaBarangays.canonicalName('Barangay Mobod'), 'Mobod');
    });

    test('accepts abbreviated prefix', () {
      expect(OroquietaBarangays.canonicalName('Brgy. Mobod'), 'Mobod');
    });

    test('normalizes Poblacion 1', () {
      expect(OroquietaBarangays.canonicalName('Poblacion 1'), 'Poblacion I');
    });

    test('normalizes Poblacion 2', () {
      expect(OroquietaBarangays.canonicalName('Poblacion 2'), 'Poblacion II');
    });

    test('normalizes Lower Langcangan', () {
      expect(
        OroquietaBarangays.canonicalName('Lower Langcangan'),
        'Langcangan Lower',
      );
    });

    test('rejects unknown barangay', () {
      expect(OroquietaBarangays.isValid('Unknown Barangay'), isFalse);
    });

    test('rejects empty barangay', () {
      expect(OroquietaBarangays.isValid(''), isFalse);
    });

    test('searches Langcangan barangays', () {
      expect(OroquietaBarangays.search('Langcangan').length, 3);
    });

    test('empty search returns all barangays', () {
      expect(OroquietaBarangays.search('').length, 47);
    });

    test('rejects unsupported required barangay', () {
      expect(
        () => OroquietaBarangays.requireValid('Unknown'),
        throwsFormatException,
      );
    });
  });

  group('PropertyAddressValidator', () {
    test('accepts Oroquieta City', () {
      expect(validator.validateCity('Oroquieta City'), isNull);
    });

    test('rejects Ozamiz City', () {
      expect(validator.validateCity('Ozamiz City'), isNotNull);
    });

    test('rejects Aloran', () {
      expect(validator.validateCity('Aloran'), isNotNull);
    });

    test('rejects Lopez Jaena', () {
      expect(validator.validateCity('Lopez Jaena'), isNotNull);
    });

    test('accepts valid barangay', () {
      expect(validator.validateBarangay('Pines'), isNull);
    });

    test('rejects missing barangay', () {
      expect(validator.validateBarangay(null), isNotNull);
    });

    test('rejects empty street', () {
      expect(validator.validateStreet(''), isNotNull);
    });

    test('rejects excessively long street', () {
      expect(validator.validateStreet(List.filled(251, 'a').join()), isNotNull);
    });

    test('formats a complete property address', () {
      expect(
        validator.buildAddress(street: 'Sample Street', barangay: 'Mobod'),
        'Sample Street, Mobod, Oroquieta City, '
        'Misamis Occidental, 7207, Philippines',
      );
    });

    test('rejects unsupported city when building address', () {
      expect(
        () => validator.buildAddress(
          street: 'Sample Street',
          barangay: 'Mobod',
          city: 'Ozamiz City',
        ),
        throwsFormatException,
      );
    });

    test('accepts supported city and barangay combination', () {
      expect(
        validator.isSupportedAddress(city: 'Oroquieta City', barangay: 'Pines'),
        isTrue,
      );
    });
  });
}
