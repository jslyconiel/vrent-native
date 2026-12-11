import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/models/property_map_item.dart';
import 'package:vrent/features/maps/services/property_map_filter.dart';

PropertyMapItem createProperty({
  String id = 'property-1',
  String title = 'Emerald Residence',
  String type = 'Boarding House',
  double price = 3500,
  int slots = 3,
  bool verified = true,
  bool published = true,
  bool restricted = false,
  double latitude = 8.1456,
  double longitude = 123.8444,
}) {
  return PropertyMapItem(
    id: id,
    title: title,
    propertyType: type,
    location: 'Ozamiz City',
    point: GeoPoint(latitude: latitude, longitude: longitude),
    price: price,
    availableSlots: slots,
    ownerVerified: verified,
    isPublished: published,
    isRestricted: restricted,
  );
}

void main() {
  group('PropertyMapItem', () {
    test('accepts valid published property', () {
      expect(createProperty().canDisplay, isTrue);
    });

    test('rejects unpublished property', () {
      expect(createProperty(published: false).canDisplay, isFalse);
    });

    test('rejects restricted property', () {
      expect(createProperty(restricted: true).canDisplay, isFalse);
    });

    test('rejects unset coordinates', () {
      expect(createProperty(latitude: 0, longitude: 0).canDisplay, isFalse);
    });

    test('rejects invalid latitude', () {
      expect(createProperty(latitude: 100).canDisplay, isFalse);
    });

    test('rejects invalid longitude', () {
      expect(createProperty(longitude: 200).canDisplay, isFalse);
    });

    test('rejects zero price', () {
      expect(createProperty(price: 0).canDisplay, isFalse);
    });

    test('rejects infinite price', () {
      expect(createProperty(price: double.infinity).canDisplay, isFalse);
    });

    test('rejects empty property id', () {
      expect(createProperty(id: '').canDisplay, isFalse);
    });

    test('identifies unavailable property', () {
      expect(createProperty(slots: 0).isAvailable, isFalse);
    });

    test('search is case insensitive', () {
      expect(createProperty().matchesSearch('EMERALD'), isTrue);
    });

    test('search matches location', () {
      expect(createProperty().matchesSearch('ozamiz'), isTrue);
    });

    test('search matches multiple terms', () {
      expect(createProperty().matchesSearch('emerald ozamiz'), isTrue);
    });
  });

  group('PropertyMapFilter', () {
    final properties = [
      createProperty(id: '1', price: 2500),
      createProperty(id: '2', price: 4500, slots: 0),
      createProperty(id: '3', price: 3000, verified: false, type: 'Apartment'),
      createProperty(id: '4', published: false),
      createProperty(id: '5', restricted: true),
    ];

    test('filters nonpublic properties', () {
      final result = const PropertyMapFilter().apply(properties);

      expect(result.length, 3);
    });

    test('filters available properties', () {
      final result = const PropertyMapFilter(availableOnly: true)
          .apply(properties);

      expect(result.length, 2);
      expect(result.every((item) => item.isAvailable), isTrue);
    });

    test('filters verified owners', () {
      final result = const PropertyMapFilter(verifiedOnly: true)
          .apply(properties);

      expect(result.length, 2);
    });

    test('filters maximum price', () {
      final result = const PropertyMapFilter(maximumPrice: 3000)
          .apply(properties);

      expect(result.length, 2);
    });

    test('filters property type', () {
      final result = const PropertyMapFilter(propertyType: 'Apartment')
          .apply(properties);

      expect(result.length, 1);
      expect(result.first.id, '3');
    });

    test('combines multiple filters', () {
      final result = const PropertyMapFilter(
        availableOnly: true,
        verifiedOnly: true,
        maximumPrice: 3000,
      ).apply(properties);

      expect(result.length, 1);
      expect(result.first.id, '1');
    });

    test('removes duplicate property ids', () {
      final result = const PropertyMapFilter().apply([
        createProperty(id: 'same'),
        createProperty(id: 'same'),
      ]);

      expect(result.length, 1);
    });

    test('returns empty result for unmatched search', () {
      final result = const PropertyMapFilter(query: 'nonexistent property')
          .apply(properties);

      expect(result, isEmpty);
    });

    test('handles empty property collection', () {
      expect(const PropertyMapFilter().apply([]), isEmpty);
    });
  });
}
