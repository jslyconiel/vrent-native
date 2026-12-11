import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/models/room.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/models/nearby_landmark.dart';
import 'package:vrent/features/maps/models/landmark_directory_entry.dart';
import 'package:vrent/features/maps/models/nearby_search_radius.dart';
import 'package:vrent/features/maps/models/property_search_origin.dart';
import 'package:vrent/features/maps/models/property_sort_option.dart';

import 'package:vrent/features/maps/services/landmark_property_search_service.dart';

void main() {
  const service = LandmarkPropertySearchService();

  const origin = GeoPoint(latitude: 8.4859, longitude: 123.8078);

  LandmarkDirectoryEntry landmark({
    String id = 'test-school',
    String name = 'Sample School',
    GeoPoint? point = origin,
    bool verified = true,
  }) {
    return LandmarkDirectoryEntry(
      id: id,
      name: name,
      category: LandmarkCategory.school,
      address: 'Sample Address, Oroquieta City',
      point: point,
      coordinatesVerified: verified,
    );
  }

  Room property({
    String id = 'test-property',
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
      title: 'Sample Property $id',
      type: type,
      location: 'Sample Address',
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

  group('PropertySearchOrigin', () {
    test('creates current location origin', () {
      final result = PropertySearchOrigin.currentLocation(point: origin);

      expect(result.isValid, isTrue);
      expect(result.isCurrentLocation, isTrue);
      expect(result.isLandmark, isFalse);
    });

    test('creates landmark origin', () {
      final result = PropertySearchOrigin.landmark(
        landmarkId: 'school',
        name: 'Sample School',
        point: origin,
      );

      expect(result.isValid, isTrue);
      expect(result.isLandmark, isTrue);
      expect(result.landmarkId, 'school');
    });

    test('rejects invalid current location', () {
      expect(
        () => PropertySearchOrigin.currentLocation(
          point: const GeoPoint(latitude: 0, longitude: 0),
        ),
        throwsArgumentError,
      );
    });

    test('rejects empty landmark ID', () {
      expect(
        () => PropertySearchOrigin.landmark(
          landmarkId: '',
          name: 'Sample School',
          point: origin,
        ),
        throwsArgumentError,
      );
    });

    test('rejects empty landmark name', () {
      expect(
        () => PropertySearchOrigin.landmark(
          landmarkId: 'school',
          name: '',
          point: origin,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid landmark coordinates', () {
      expect(
        () => PropertySearchOrigin.landmark(
          landmarkId: 'school',
          name: 'Sample School',
          point: const GeoPoint(latitude: 100, longitude: 0),
        ),
        throwsArgumentError,
      );
    });

    test('formats landmark search label', () {
      final result = service.createOrigin(landmark());

      expect(result.displayLabel, 'Near Sample School');
    });
  });

  group('Landmark eligibility', () {
    test('accepts verified landmark', () {
      expect(service.canUseLandmark(landmark()), isTrue);
    });

    test('rejects unverified landmark', () {
      expect(service.canUseLandmark(landmark(verified: false)), isFalse);
    });

    test('rejects missing coordinates', () {
      expect(service.canUseLandmark(landmark(point: null)), isFalse);
    });

    test('rejects invalid coordinates', () {
      expect(
        service.canUseLandmark(
          landmark(point: const GeoPoint(latitude: 0, longitude: 0)),
        ),
        isFalse,
      );
    });

    test('excludes unverified directory entries', () {
      final results = service.availableLandmarks([
        landmark(id: 'verified'),
        landmark(id: 'unverified', verified: false),
      ]);

      expect(results.length, 1);
      expect(results.first.id, 'verified');
    });

    test('removes duplicate landmark IDs', () {
      final results = service.availableLandmarks([landmark(), landmark()]);

      expect(results.length, 1);
    });

    test('sorts landmarks alphabetically', () {
      final results = service.availableLandmarks([
        landmark(id: 'z', name: 'Zeta School'),
        landmark(id: 'a', name: 'Alpha School'),
      ]);

      expect(results.first.id, 'a');
    });

    test('searches landmark names', () {
      final results = service.searchLandmarks(
        landmarks: [
          landmark(id: 'a', name: 'Alpha School'),
          landmark(id: 'b', name: 'Beta School'),
        ],
        query: 'alpha',
      );

      expect(results.length, 1);
      expect(results.first.id, 'a');
    });

    test('cannot create origin from unverified entry', () {
      expect(
        () => service.createOrigin(landmark(verified: false)),
        throwsStateError,
      );
    });

    test('empty directory returns empty results', () {
      expect(service.availableLandmarks([]), isEmpty);
    });
  });

  group('Landmark property searching', () {
    test('includes property inside search radius', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property()],
        radius: NearbySearchRadius.kilometer1,
      );

      expect(results.length, 1);
    });

    test('excludes property outside search radius', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property(latitude: 8.5100)],
        radius: NearbySearchRadius.meters500,
      );

      expect(results, isEmpty);
    });

    test('sorts nearest properties first', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [
          property(id: 'far', latitude: 8.5000),
          property(id: 'near', latitude: 8.4870),
        ],
      );

      expect(results.first.room.id, 'near');
    });

    test('sorts cheapest properties first', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [
          property(id: 'expensive', price: 5000),
          property(id: 'cheap', price: 2000),
        ],
        sortOption: PropertySortOption.lowestPrice,
      );

      expect(results.first.room.id, 'cheap');
    });

    test('excludes unsupported cities', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property(city: 'Ozamiz City')],
      );

      expect(results, isEmpty);
    });

    test('excludes unpublished properties', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property(published: false)],
      );

      expect(results, isEmpty);
    });

    test('excludes restricted properties', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property(restricted: true)],
      );

      expect(results, isEmpty);
    });

    test('filters unavailable properties', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property(slots: 0)],
        availableOnly: true,
      );

      expect(results, isEmpty);
    });

    test('filters unverified owners', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property(verified: false)],
        verifiedOwnersOnly: true,
      );

      expect(results, isEmpty);
    });

    test('filters maximum monthly rent', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property(price: 6000)],
        maximumPrice: 3000,
      );

      expect(results, isEmpty);
    });

    test('filters property type', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [
          property(id: 'boarding', type: 'Boarding House'),
          property(id: 'apartment', type: 'Apartment'),
        ],
        propertyType: 'Apartment',
      );

      expect(results.length, 1);
      expect(results.first.room.id, 'apartment');
    });

    test('applies result limit after sorting', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [
          property(id: 'near-expensive', latitude: 8.4870, price: 5000),
          property(id: 'far-cheap', latitude: 8.5000, price: 2000),
        ],
        sortOption: PropertySortOption.lowestPrice,
        limit: 1,
      );

      expect(results.length, 1);
      expect(results.first.room.id, 'far-cheap');
    });

    test('rejects invalid result limit', () {
      expect(
        () => service.findNearLandmark(
          landmark: landmark(),
          properties: [],
          limit: 0,
        ),
        throwsArgumentError,
      );
    });

    test('supports GPS search origin', () {
      final searchOrigin = PropertySearchOrigin.currentLocation(point: origin);

      final results = service.findNearOrigin(
        origin: searchOrigin,
        properties: [property()],
      );

      expect(results.length, 1);
    });

    test('returns immutable results', () {
      final results = service.findNearLandmark(
        landmark: landmark(),
        properties: [property()],
      );

      expect(() => results.clear(), throwsUnsupportedError);
    });
  });
}
