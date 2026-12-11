import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/data/oroquieta_landmarks.dart';
import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/models/nearby_landmark.dart';
import 'package:vrent/features/maps/models/landmark_directory_entry.dart';

void main() {
  group('OroquietaLandmarks', () {
    test('contains eight directory entries', () {
      expect(OroquietaLandmarks.totalCount, 8);
    });

    test('all entries belong to Oroquieta', () {
      expect(
        OroquietaLandmarks.entries.every(
          (entry) => entry.address.contains('Oroquieta City'),
        ),
        isTrue,
      );
    });

    test('all landmark ids are unique', () {
      final ids = OroquietaLandmarks.entries.map((entry) => entry.id).toSet();

      expect(ids.length, OroquietaLandmarks.totalCount);
    });

    test('contains five educational institutions', () {
      expect(OroquietaLandmarks.schools.length, 5);
    });

    test('finds Stella Maris College', () {
      final result = OroquietaLandmarks.search('stella maris');

      expect(result.length, 1);
      expect(result.first.name, 'Stella Maris College');
    });

    test('search is case insensitive', () {
      expect(OroquietaLandmarks.search('SOUTHERN CAPITAL').length, 1);
    });

    test('filters government destinations', () {
      final result = OroquietaLandmarks.search(
        '',
        category: LandmarkCategory.government,
      );

      expect(result.length, 1);
    });

    test('finds landmark by id', () {
      final result = OroquietaLandmarks.findById('oroquieta-city-plaza');

      expect(result, isNotNull);
      expect(result!.name, 'Oroquieta City Plaza');
    });

    test('returns null for unknown id', () {
      expect(OroquietaLandmarks.findById('unknown'), isNull);
    });

    test('returns empty unmatched search', () {
      expect(OroquietaLandmarks.search('La Salle Ozamiz'), isEmpty);
    });
  });

  group('LandmarkDirectoryEntry', () {
    test('rejects missing coordinates', () {
      const entry = LandmarkDirectoryEntry(
        id: 'test',
        name: 'Test Landmark',
        category: LandmarkCategory.other,
      );

      expect(entry.hasVerifiedLocation, isFalse);
      expect(entry.toNearbyLandmark(), isNull);
    });

    test('rejects unverified coordinates', () {
      const entry = LandmarkDirectoryEntry(
        id: 'test',
        name: 'Test Landmark',
        category: LandmarkCategory.other,
        point: GeoPoint(latitude: 8.4859, longitude: 123.8078),
      );

      expect(entry.hasVerifiedLocation, isFalse);
    });

    test('accepts verified valid coordinates', () {
      const entry = LandmarkDirectoryEntry(
        id: 'test',
        name: 'Test Landmark',
        category: LandmarkCategory.other,
        coordinatesVerified: true,
        point: GeoPoint(latitude: 8.4859, longitude: 123.8078),
      );

      expect(entry.hasVerifiedLocation, isTrue);
      expect(entry.toNearbyLandmark(), isNotNull);
    });

    test('rejects invalid verified coordinates', () {
      const entry = LandmarkDirectoryEntry(
        id: 'test',
        name: 'Test Landmark',
        category: LandmarkCategory.other,
        coordinatesVerified: true,
        point: GeoPoint(latitude: 100, longitude: 200),
      );

      expect(entry.hasVerifiedLocation, isFalse);
    });
  });
}
