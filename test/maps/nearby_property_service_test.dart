import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/models/room.dart';

import 'package:vrent/features/maps/models/geo_point.dart';

import 'package:vrent/features/maps/models/nearby_property.dart';

import 'package:vrent/features/maps/services/nearby_property_service.dart';

void main() {
  const service = NearbyPropertyService();

  const origin = GeoPoint(latitude: 8.4859, longitude: 123.8078);

  Room property({
    String id = 'property-1',
    String city = 'Oroquieta City',
    String type = 'Boarding House',
    double latitude = 8.4890,
    double longitude = 123.8078,
    double price = 2500,
    int slots = 3,
    bool published = true,
    bool restricted = false,
    bool verified = true,
  }) {
    return Room(
      id: id,
      title: 'Test Property',
      type: type,
      location: 'Test Address',
      city: city,
      price: price,
      ownerId: 'test-owner',
      latitude: latitude,
      longitude: longitude,
      slotsAvailable: slots,
      totalSlots: 5,
      isPublished: published,
      isRestricted: restricted,
      ownerVerified: verified,
    );
  }

  group('Distance calculation', () {
    test('same location has zero distance', () {
      expect(
        service.calculateDistanceMeters(origin, origin),
        closeTo(0, 0.001),
      );
    });

    test('calculates approximate distance', () {
      const destination = GeoPoint(latitude: 8.4890, longitude: 123.8078);

      final distance = service.calculateDistanceMeters(origin, destination);

      expect(distance, closeTo(345, 5));
    });

    test('distance is symmetric', () {
      const destination = GeoPoint(latitude: 8.4900, longitude: 123.8100);

      expect(
        service.calculateDistanceMeters(origin, destination),
        closeTo(service.calculateDistanceMeters(destination, origin), 0.001),
      );
    });

    test('rejects missing coordinates', () {
      expect(
        () => service.calculateDistanceMeters(
          origin,
          const GeoPoint(latitude: 0, longitude: 0),
        ),
        throwsArgumentError,
      );
    });
  });

  group('Property eligibility', () {
    test('accepts eligible property', () {
      expect(service.isEligibleProperty(property()), isTrue);
    });

    test('rejects unpublished property', () {
      expect(service.isEligibleProperty(property(published: false)), isFalse);
    });

    test('rejects restricted property', () {
      expect(service.isEligibleProperty(property(restricted: true)), isFalse);
    });

    test('rejects unsupported city', () {
      expect(
        service.isEligibleProperty(property(city: 'Ozamiz City')),
        isFalse,
      );
    });

    test('rejects invalid coordinates', () {
      expect(service.isEligibleProperty(property(latitude: 100)), isFalse);
    });

    test('rejects missing map pin', () {
      expect(
        service.isEligibleProperty(property(latitude: 0, longitude: 0)),
        isFalse,
      );
    });

    test('rejects invalid price', () {
      expect(service.isEligibleProperty(property(price: -100)), isFalse);
    });

    test('filters unavailable properties', () {
      expect(
        service.isEligibleProperty(property(slots: 0), availableOnly: true),
        isFalse,
      );
    });

    test('filters unverified owners', () {
      expect(
        service.isEligibleProperty(
          property(verified: false),
          verifiedOwnersOnly: true,
        ),
        isFalse,
      );
    });
  });

  group('Nearby property filtering', () {
    test('includes property within radius', () {
      final results = service.findNearby(
        origin: origin,
        properties: [property()],
        radiusMeters: 1000,
      );

      expect(results.length, 1);
    });

    test('excludes property outside radius', () {
      final results = service.findNearby(
        origin: origin,
        properties: [property()],
        radiusMeters: 100,
      );

      expect(results, isEmpty);
    });

    test('sorts nearest properties first', () {
      final results = service.findNearby(
        origin: origin,
        properties: [
          property(id: 'far', latitude: 8.5000),
          property(id: 'near', latitude: 8.4870),
        ],
        radiusMeters: 3000,
      );

      expect(results.first.room.id, 'near');
      expect(results.last.room.id, 'far');
    });

    test('filters maximum price', () {
      final results = service.findNearby(
        origin: origin,
        properties: [
          property(id: 'cheap', price: 2000),
          property(id: 'expensive', price: 6000),
        ],
        maximumPrice: 3000,
      );

      expect(results.length, 1);
      expect(results.first.room.id, 'cheap');
    });

    test('filters property type', () {
      final results = service.findNearby(
        origin: origin,
        properties: [
          property(id: 'boarding', type: 'Boarding House'),
          property(id: 'apartment', type: 'Apartment'),
        ],
        propertyType: 'Apartment',
      );

      expect(results.length, 1);
      expect(results.first.room.id, 'apartment');
    });

    test('removes duplicate property IDs', () {
      final results = service.findNearby(
        origin: origin,
        properties: [property(), property()],
      );

      expect(results.length, 1);
    });

    test('respects result limit', () {
      final results = service.findNearby(
        origin: origin,
        properties: [
          property(id: 'one'),
          property(id: 'two'),
          property(id: 'three'),
        ],
        limit: 2,
      );

      expect(results.length, 2);
    });

    test('rejects invalid radius', () {
      expect(
        () => service.findNearby(
          origin: origin,
          properties: [],
          radiusMeters: -1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects excessive radius', () {
      expect(
        () => service.findNearby(
          origin: origin,
          properties: [],
          radiusMeters: 50000,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid maximum price', () {
      expect(
        () => service.findNearby(
          origin: origin,
          properties: [],
          maximumPrice: -100,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid limit', () {
      expect(
        () => service.findNearby(origin: origin, properties: [], limit: 0),
        throwsArgumentError,
      );
    });

    test('empty property list returns empty results', () {
      expect(service.findNearby(origin: origin, properties: []), isEmpty);
    });
  });

  group('Nearby property model', () {
    test('formats meters correctly', () {
      final nearby = NearbyProperty(room: property(), distanceMeters: 350);

      expect(nearby.formattedDistance, '350 m');
      expect(nearby.isVeryClose, isTrue);
    });

    test('formats kilometers correctly', () {
      final nearby = NearbyProperty(room: property(), distanceMeters: 1500);

      expect(nearby.formattedDistance, '1.5 km');
    });

    test('provides correct proximity label', () {
      final nearby = NearbyProperty(room: property(), distanceMeters: 750);

      expect(nearby.proximityLabel, 'Nearby');
    });

    test('handles invalid distance', () {
      final nearby = NearbyProperty(room: property(), distanceMeters: -1);

      expect(nearby.isValid, isFalse);

      expect(nearby.formattedDistance, 'Distance unavailable');
    });
  });
}
