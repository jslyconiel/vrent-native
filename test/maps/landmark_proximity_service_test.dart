import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/models/nearby_landmark.dart';
import 'package:vrent/features/maps/models/landmark_proximity.dart';
import 'package:vrent/features/maps/services/landmark_proximity_service.dart';

void main() {
  const service = LandmarkProximityService();

  const origin = GeoPoint(latitude: 8.1456, longitude: 123.8444);

  const university = NearbyLandmark(
    id: 'university',
    name: 'Sample University',
    category: LandmarkCategory.university,
    point: GeoPoint(latitude: 8.1490, longitude: 123.8444),
  );

  const hospital = NearbyLandmark(
    id: 'hospital',
    name: 'Sample Hospital',
    category: LandmarkCategory.hospital,
    point: GeoPoint(latitude: 8.1550, longitude: 123.8444),
  );

  const invalid = NearbyLandmark(
    id: 'invalid',
    name: 'Invalid Landmark',
    category: LandmarkCategory.other,
    point: GeoPoint(latitude: 0, longitude: 0),
  );

  group('LandmarkProximityService', () {
    test('same location has zero distance', () {
      expect(
        service.calculateDistanceMeters(origin, origin),
        closeTo(0, 0.001),
      );
    });

    test('calculates geographic distance', () {
      final distance = service.calculateDistanceMeters(
        origin,
        university.point,
      );

      expect(distance, closeTo(378, 2));
    });

    test('distance is symmetrical', () {
      final forward = service.calculateDistanceMeters(origin, university.point);

      final reverse = service.calculateDistanceMeters(university.point, origin);

      expect(forward, closeTo(reverse, 0.001));
    });

    test('rejects invalid coordinates', () {
      expect(
        () => service.calculateDistanceMeters(origin, invalid.point),
        throwsFormatException,
      );
    });

    test('sorts nearest landmarks first', () {
      final result = service.findNearby(
        origin: origin,
        landmarks: [hospital, university],
      );

      expect(result.length, 2);
      expect(result.first.landmark.id, 'university');
    });

    test('filters by maximum distance', () {
      final result = service.findNearby(
        origin: origin,
        landmarks: [hospital, university],
        maximumDistanceMeters: 500,
      );

      expect(result.length, 1);
      expect(result.first.landmark.id, 'university');
    });

    test('filters by category', () {
      final result = service.findNearby(
        origin: origin,
        landmarks: [hospital, university],
        category: LandmarkCategory.hospital,
      );

      expect(result.length, 1);
      expect(result.first.landmark.id, 'hospital');
    });

    test('excludes invalid landmarks', () {
      final result = service.findNearby(
        origin: origin,
        landmarks: [invalid, university],
      );

      expect(result.length, 1);
    });

    test('removes duplicate landmarks', () {
      final result = service.findNearby(
        origin: origin,
        landmarks: [university, university],
      );

      expect(result.length, 1);
    });

    test('respects result limit', () {
      final result = service.findNearby(
        origin: origin,
        landmarks: [hospital, university],
        limit: 1,
      );

      expect(result.length, 1);
      expect(result.first.landmark.id, 'university');
    });

    test('handles empty landmarks', () {
      expect(service.findNearby(origin: origin, landmarks: []), isEmpty);
    });

    test('handles invalid origin', () {
      expect(
        service.findNearby(origin: invalid.point, landmarks: [university]),
        isEmpty,
      );
    });

    test('rejects negative search radius', () {
      expect(
        () => service.findNearby(
          origin: origin,
          landmarks: [university],
          maximumDistanceMeters: -1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects infinite search radius', () {
      expect(
        () => service.findNearby(
          origin: origin,
          landmarks: [university],
          maximumDistanceMeters: double.infinity,
        ),
        throwsArgumentError,
      );
    });

    test('handles zero result limit', () {
      expect(
        service.findNearby(origin: origin, landmarks: [university], limit: 0),
        isEmpty,
      );
    });
  });

  group('LandmarkProximity', () {
    test('formats meters', () {
      const result = LandmarkProximity(
        landmark: university,
        distanceMeters: 450,
      );

      expect(result.formattedDistance, '450 m');
      expect(result.isVeryClose, isTrue);
    });

    test('formats kilometers', () {
      const result = LandmarkProximity(
        landmark: university,
        distanceMeters: 1250,
      );

      expect(result.formattedDistance, '1.3 km');
    });

    test('identifies nearby destination', () {
      const result = LandmarkProximity(
        landmark: university,
        distanceMeters: 800,
      );

      expect(result.isNearby, isTrue);
      expect(result.proximityLabel, 'Nearby');
    });

    test('identifies distant destination', () {
      const result = LandmarkProximity(
        landmark: university,
        distanceMeters: 4500,
      );

      expect(result.isNearby, isFalse);
      expect(result.proximityLabel, 'Farther away');
    });

    test('rejects invalid distance', () {
      const result = LandmarkProximity(
        landmark: university,
        distanceMeters: -10,
      );

      expect(result.isValid, isFalse);
      expect(result.formattedDistance, 'Distance unavailable');
    });
  });

  group('NearbyLandmark', () {
    test('matches case-insensitive search', () {
      expect(university.matchesSearch('UNIVERSITY'), isTrue);
    });

    test('rejects unmatched search', () {
      expect(university.matchesSearch('airport'), isFalse);
    });

    test('rejects invalid location', () {
      expect(invalid.isValid, isFalse);
    });
  });
}
