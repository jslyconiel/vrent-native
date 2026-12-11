import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/models/neighborhood_category.dart';
import 'package:vrent/features/maps/models/neighborhood_establishment.dart';
import 'package:vrent/features/maps/services/neighborhood_proximity_service.dart';
import 'package:vrent/features/maps/data/oroquieta_neighborhood_directory.dart';

void main() {
  const service = NeighborhoodProximityService();

  const origin = GeoPoint(latitude: 8.4859, longitude: 123.8078);

  NeighborhoodEstablishment createEntry({
    String id = 'test-school',
    String name = 'Test School',
    String city = 'Oroquieta City',
    String source = 'Synthetic test data',
    bool verified = true,
    bool active = true,
    NeighborhoodCategory category = NeighborhoodCategory.education,
    GeoPoint? point = origin,
  }) {
    return NeighborhoodEstablishment(
      id: id,
      name: name,
      category: category,
      address: 'Test address',
      city: city,
      point: point,
      source: source,
      coordinatesVerified: verified,
      isActive: active,
    );
  }

  group('Neighborhood categories', () {
    test('supports 12 categories', () {
      expect(NeighborhoodCategory.values.length, 12);
    });

    test('education is essential', () {
      expect(NeighborhoodCategory.education.isEssential, isTrue);
    });

    test('healthcare is essential', () {
      expect(NeighborhoodCategory.healthcare.isEssential, isTrue);
    });

    test('recreation is not essential', () {
      expect(NeighborhoodCategory.recreation.isEssential, isFalse);
    });

    test('all categories have labels', () {
      for (final category in NeighborhoodCategory.values) {
        expect(category.label.isNotEmpty, isTrue);
      }
    });
  });

  group('Neighborhood establishment', () {
    test('accepts valid verified establishment', () {
      expect(createEntry().canDisplay, isTrue);
    });

    test('rejects unverified establishment', () {
      expect(createEntry(verified: false).canDisplay, isFalse);
    });

    test('rejects inactive establishment', () {
      expect(createEntry(active: false).canDisplay, isFalse);
    });

    test('rejects establishments outside service city', () {
      expect(createEntry(city: 'Other City').canDisplay, isFalse);
    });

    test('rejects missing coordinates', () {
      expect(createEntry(point: null).canDisplay, isFalse);
    });

    test('rejects missing verification source', () {
      expect(createEntry(source: '').canDisplay, isFalse);
    });

    test('rejects empty name', () {
      expect(createEntry(name: '').canDisplay, isFalse);
    });

    test('supports case insensitive search', () {
      expect(createEntry().matchesSearch('SCHOOL'), isTrue);
    });

    test('rejects unrelated search', () {
      expect(createEntry().matchesSearch('airport'), isFalse);
    });

    test('includes city in full address', () {
      expect(createEntry().fullAddress, contains('Oroquieta City'));
    });
  });

  group('Distance calculations', () {
    test('same location has zero distance', () {
      expect(
        service.calculateDistanceMeters(origin, origin),
        closeTo(0, 0.001),
      );
    });

    test('calculates approximate geographic distance', () {
      const destination = GeoPoint(latitude: 8.4959, longitude: 123.8078);

      expect(
        service.calculateDistanceMeters(origin, destination),
        closeTo(1112, 5),
      );
    });

    test('rejects invalid origin', () {
      expect(
        () => service.calculateDistanceMeters(
          const GeoPoint(latitude: 0, longitude: 0),
          origin,
        ),
        throwsArgumentError,
      );
    });

    test('formats meters correctly', () {
      final item = NearbyEstablishment(
        establishment: createEntry(),
        distanceMeters: 250,
      );

      expect(item.formattedDistance, '250 m');
    });

    test('formats kilometers correctly', () {
      final item = NearbyEstablishment(
        establishment: createEntry(),
        distanceMeters: 1500,
      );

      expect(item.formattedDistance, '1.5 km');
    });

    test('rejects negative distance', () {
      final item = NearbyEstablishment(
        establishment: createEntry(),
        distanceMeters: -1,
      );

      expect(item.isValid, isFalse);
    });
  });

  group('Nearby establishment filtering', () {
    test('returns eligible establishment', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [createEntry()],
      );

      expect(results.length, 1);
    });

    test('excludes unverified establishments', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [createEntry(verified: false)],
      );

      expect(results, isEmpty);
    });

    test('excludes inactive establishments', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [createEntry(active: false)],
      );

      expect(results, isEmpty);
    });

    test('excludes other cities', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [createEntry(city: 'Other City')],
      );

      expect(results, isEmpty);
    });

    test('filters by category', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [
          createEntry(),
          createEntry(
            id: 'test-hospital',
            category: NeighborhoodCategory.healthcare,
          ),
        ],
        category: NeighborhoodCategory.healthcare,
      );

      expect(results.length, 1);

      expect(
        results.first.establishment.category,
        NeighborhoodCategory.healthcare,
      );
    });

    test('filters essential services', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [
          createEntry(),
          createEntry(
            id: 'test-park',
            category: NeighborhoodCategory.recreation,
          ),
        ],
        essentialOnly: true,
      );

      expect(results.length, 1);
    });

    test('filters by radius', () {
      final results = service.findNearby(
        origin: origin,
        radiusMeters: 500,
        establishments: [
          createEntry(
            point: const GeoPoint(latitude: 8.5059, longitude: 123.8078),
          ),
        ],
      );

      expect(results, isEmpty);
    });

    test('sorts nearest first', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [
          createEntry(
            id: 'far',
            point: const GeoPoint(latitude: 8.4959, longitude: 123.8078),
          ),
          createEntry(id: 'near'),
        ],
      );

      expect(results.first.establishment.id, 'near');
    });

    test('prevents duplicate IDs', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [createEntry(), createEntry()],
      );

      expect(results.length, 1);
    });

    test('supports result limit', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [
          createEntry(id: 'one'),
          createEntry(id: 'two'),
        ],
        limit: 1,
      );

      expect(results.length, 1);
    });

    test('supports keyword filtering', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [
          createEntry(),
          createEntry(id: 'hospital', name: 'Test Hospital'),
        ],
        query: 'hospital',
      );

      expect(results.length, 1);
      expect(results.first.establishment.id, 'hospital');
    });

    test('rejects invalid radius', () {
      expect(
        () => service.findNearby(
          origin: origin,
          establishments: [],
          radiusMeters: -100,
        ),
        throwsArgumentError,
      );
    });

    test('rejects excessive radius', () {
      expect(
        () => service.findNearby(
          origin: origin,
          establishments: [],
          radiusMeters: 50000,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid result limit', () {
      expect(
        () => service.findNearby(origin: origin, establishments: [], limit: 0),
        throwsArgumentError,
      );
    });

    test('groups results by category', () {
      final results = service.findNearby(
        origin: origin,
        establishments: [
          createEntry(),
          createEntry(
            id: 'hospital',
            category: NeighborhoodCategory.healthcare,
          ),
        ],
      );

      final grouped = service.groupByCategory(results);

      expect(grouped.length, 2);
      expect(grouped[NeighborhoodCategory.education]!.length, 1);
    });
  });

  group('Oroquieta neighborhood directory', () {
    test('uses correct service city', () {
      expect(OroquietaNeighborhoodDirectory.city, 'Oroquieta City');
    });

    test('verified entries are eligible for display', () {
      expect(
        OroquietaNeighborhoodDirectory.verifiedEntries.every(
          (entry) => entry.canDisplay,
        ),
        isTrue,
      );
    });

    test('directory readiness matches verified entries', () {
      expect(
        OroquietaNeighborhoodDirectory.isReady,
        OroquietaNeighborhoodDirectory.verifiedCount > 0,
      );
    });

    test('category counts include every category', () {
      expect(OroquietaNeighborhoodDirectory.categoryCounts().length, 12);
    });
  });
}
