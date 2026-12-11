import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/models/room.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/models/nearby_property.dart';
import 'package:vrent/features/maps/models/property_sort_option.dart';

import 'package:vrent/features/maps/services/property_sort_service.dart';

void main() {
  const service = PropertySortService();

  const origin = GeoPoint(latitude: 8.4859, longitude: 123.8078);

  Room property({
    required String id,
    String title = 'Test Property',
    double price = 3000,
    double latitude = 8.4890,
    double longitude = 123.8078,
    int slots = 2,
    bool verified = true,
  }) {
    return Room(
      id: id,
      title: title,
      type: 'Boarding House',
      location: 'Sample Address',
      city: 'Oroquieta City',
      price: price,
      ownerId: 'test-owner',
      latitude: latitude,
      longitude: longitude,
      slotsAvailable: slots,
      totalSlots: 10,
      ownerVerified: verified,
      isPublished: true,
    );
  }

  group('PropertySortOption', () {
    test('contains six sorting options', () {
      expect(PropertySortOption.values.length, 6);
    });

    test('default option is lowest price', () {
      expect(PropertySortOption.defaultOption, PropertySortOption.lowestPrice);
    });

    test('nearest sorting requires location', () {
      expect(PropertySortOption.nearest.requiresLocation, isTrue);
    });

    test('nearest unavailable without location', () {
      expect(
        PropertySortOption.availableOptions(hasLocation: false),
        isNot(contains(PropertySortOption.nearest)),
      );
    });

    test('all options available with location', () {
      expect(PropertySortOption.availableOptions(hasLocation: true).length, 6);
    });

    test('nearest falls back without location', () {
      expect(
        PropertySortOption.nearest.resolve(hasLocation: false),
        PropertySortOption.lowestPrice,
      );
    });
  });

  group('PropertySortService', () {
    test('sorts lowest price first', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'expensive', price: 6000),
          property(id: 'cheap', price: 2000),
        ],
        option: PropertySortOption.lowestPrice,
      );

      expect(results.first.id, 'cheap');
    });

    test('sorts highest price first', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'cheap', price: 2000),
          property(id: 'expensive', price: 6000),
        ],
        option: PropertySortOption.highestPrice,
      );

      expect(results.first.id, 'expensive');
    });

    test('sorts available spaces descending', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'few', slots: 1),
          property(id: 'many', slots: 5),
        ],
        option: PropertySortOption.mostAvailable,
      );

      expect(results.first.id, 'many');
    });

    test('sorts names alphabetically', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'z', title: 'Zeta Residence'),
          property(id: 'a', title: 'Alpha Residence'),
        ],
        option: PropertySortOption.alphabetical,
      );

      expect(results.first.id, 'a');
    });

    test('alphabetical sorting ignores case', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'b', title: 'Beta Residence'),
          property(id: 'a', title: 'alpha Residence'),
        ],
        option: PropertySortOption.alphabetical,
      );

      expect(results.first.id, 'a');
    });

    test('verified owners appear first', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'unverified', verified: false),
          property(id: 'verified', verified: true),
        ],
        option: PropertySortOption.verifiedFirst,
      );

      expect(results.first.id, 'verified');
    });

    test('nearest properties appear first', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'far', latitude: 8.5100),
          property(id: 'near', latitude: 8.4870),
        ],
        option: PropertySortOption.nearest,
        origin: origin,
      );

      expect(results.first.id, 'near');
    });

    test('missing coordinates appear last', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'missing', latitude: 0, longitude: 0),
          property(id: 'valid'),
        ],
        option: PropertySortOption.nearest,
        origin: origin,
      );

      expect(results.last.id, 'missing');
    });

    test('nearest without origin sorts by price', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'expensive', price: 5000),
          property(id: 'cheap', price: 2000),
        ],
        option: PropertySortOption.nearest,
      );

      expect(results.first.id, 'cheap');
    });

    test('invalid origin sorts by price', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'expensive', price: 5000),
          property(id: 'cheap', price: 2000),
        ],
        option: PropertySortOption.nearest,
        origin: const GeoPoint(latitude: 0, longitude: 0),
      );

      expect(results.first.id, 'cheap');
    });

    test('invalid prices appear last ascending', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'invalid', price: -1),
          property(id: 'valid', price: 3000),
        ],
        option: PropertySortOption.lowestPrice,
      );

      expect(results.last.id, 'invalid');
    });

    test('invalid prices appear last descending', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'invalid', price: double.nan),
          property(id: 'valid', price: 3000),
        ],
        option: PropertySortOption.highestPrice,
      );

      expect(results.last.id, 'invalid');
    });

    test('equal prices use alphabetical ordering', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'b', title: 'Beta'),
          property(id: 'a', title: 'Alpha'),
        ],
      );

      expect(results.first.id, 'a');
    });

    test('equal names use property ID ordering', () {
      final results = service.sortProperties(
        properties: [
          property(id: 'b'),
          property(id: 'a'),
        ],
      );

      expect(results.first.id, 'a');
    });

    test('does not modify original list', () {
      final original = [
        property(id: 'expensive', price: 5000),
        property(id: 'cheap', price: 2000),
      ];

      service.sortProperties(properties: original);

      expect(original.first.id, 'expensive');
    });

    test('returned list is immutable', () {
      final results = service.sortProperties(properties: [property(id: 'one')]);

      expect(() => results.clear(), throwsUnsupportedError);
    });

    test('empty list returns empty results', () {
      expect(service.sortProperties(properties: []), isEmpty);
    });
  });

  group('Nearby property sorting', () {
    test('sorts existing nearby distances', () {
      final results = service.sortNearbyProperties(
        properties: [
          NearbyProperty(room: property(id: 'far'), distanceMeters: 1500),
          NearbyProperty(room: property(id: 'near'), distanceMeters: 300),
        ],
      );

      expect(results.first.room.id, 'near');
    });

    test('sorts nearby properties by price', () {
      final results = service.sortNearbyProperties(
        properties: [
          NearbyProperty(
            room: property(id: 'expensive', price: 6000),
            distanceMeters: 300,
          ),
          NearbyProperty(
            room: property(id: 'cheap', price: 2000),
            distanceMeters: 800,
          ),
        ],
        option: PropertySortOption.lowestPrice,
      );

      expect(results.first.room.id, 'cheap');
      expect(results.first.distanceMeters, 800);
    });

    test('invalid nearby distances appear last', () {
      final results = service.sortNearbyProperties(
        properties: [
          NearbyProperty(room: property(id: 'invalid'), distanceMeters: -1),
          NearbyProperty(room: property(id: 'valid'), distanceMeters: 500),
        ],
      );

      expect(results.last.room.id, 'invalid');
    });

    test('nearby results are immutable', () {
      final results = service.sortNearbyProperties(
        properties: [
          NearbyProperty(room: property(id: 'one'), distanceMeters: 500),
        ],
      );

      expect(() => results.clear(), throwsUnsupportedError);
    });
  });
}
