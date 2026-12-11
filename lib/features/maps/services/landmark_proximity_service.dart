import 'dart:math' as math;

import '../models/geo_point.dart';
import '../models/nearby_landmark.dart';
import '../models/landmark_proximity.dart';

class LandmarkProximityService {
  const LandmarkProximityService();

  static const double earthRadiusMeters = 6371000;

  double _radians(double degrees) {
    return degrees * math.pi / 180;
  }

  double calculateDistanceMeters(GeoPoint origin, GeoPoint destination) {
    if (!origin.hasLocation || !destination.hasLocation) {
      throw const FormatException('Valid coordinates are required.');
    }

    final latitude1 = _radians(origin.latitude);
    final latitude2 = _radians(destination.latitude);

    final deltaLatitude = _radians(destination.latitude - origin.latitude);

    final deltaLongitude = _radians(destination.longitude - origin.longitude);

    final sinLatitude = math.sin(deltaLatitude / 2);

    final sinLongitude = math.sin(deltaLongitude / 2);

    final a =
        sinLatitude * sinLatitude +
        math.cos(latitude1) * math.cos(latitude2) * sinLongitude * sinLongitude;

    final normalized = a.clamp(0.0, 1.0).toDouble();

    final c = 2 * math.atan2(math.sqrt(normalized), math.sqrt(1 - normalized));

    return earthRadiusMeters * c;
  }

  List<LandmarkProximity> findNearby({
    required GeoPoint origin,
    required Iterable<NearbyLandmark> landmarks,
    double maximumDistanceMeters = 5000,
    LandmarkCategory? category,
    int limit = 10,
  }) {
    if (!origin.hasLocation) {
      return const [];
    }

    if (!maximumDistanceMeters.isFinite || maximumDistanceMeters < 0) {
      throw ArgumentError('Invalid maximum distance.');
    }

    if (limit <= 0) {
      return const [];
    }

    final results = <LandmarkProximity>[];
    final seenIds = <String>{};

    for (final landmark in landmarks) {
      if (!landmark.isValid) {
        continue;
      }

      if (category != null && landmark.category != category) {
        continue;
      }

      final distance = calculateDistanceMeters(origin, landmark.point);

      if (distance > maximumDistanceMeters) {
        continue;
      }

      if (!seenIds.add(landmark.id)) {
        continue;
      }

      results.add(
        LandmarkProximity(landmark: landmark, distanceMeters: distance),
      );
    }

    results.sort((a, b) {
      final comparison = a.distanceMeters.compareTo(b.distanceMeters);

      if (comparison != 0) {
        return comparison;
      }

      return a.landmark.id.compareTo(b.landmark.id);
    });

    return List.unmodifiable(results.take(limit));
  }
}
