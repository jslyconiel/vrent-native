import 'dart:math' as math;

import '../data/oroquieta_neighborhood_directory.dart';
import '../models/geo_point.dart';
import '../models/neighborhood_category.dart';
import '../models/neighborhood_establishment.dart';

class NeighborhoodProximityService {
  const NeighborhoodProximityService();

  static const double earthRadiusMeters = 6371000;
  static const double defaultRadiusMeters = 3000;
  static const double maximumRadiusMeters = 30000;

  double _toRadians(double degrees) {
    return degrees * math.pi / 180;
  }

  double calculateDistanceMeters(GeoPoint origin, GeoPoint destination) {
    if (!origin.hasLocation || !destination.hasLocation) {
      throw ArgumentError('Invalid location coordinates.');
    }

    final lat1 = _toRadians(origin.latitude);
    final lat2 = _toRadians(destination.latitude);

    final deltaLat = _toRadians(destination.latitude - origin.latitude);

    final deltaLon = _toRadians(destination.longitude - origin.longitude);

    final a =
        math.pow(math.sin(deltaLat / 2), 2) +
        math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(deltaLon / 2), 2);

    final safeA = a.clamp(0.0, 1.0).toDouble();

    final c = 2 * math.atan2(math.sqrt(safeA), math.sqrt(1 - safeA));

    return earthRadiusMeters * c;
  }

  List<NearbyEstablishment> findNearby({
    required GeoPoint origin,
    required Iterable<NeighborhoodEstablishment> establishments,
    double radiusMeters = defaultRadiusMeters,
    NeighborhoodCategory? category,
    bool essentialOnly = false,
    String query = '',
    int? limit,
  }) {
    if (!origin.hasLocation) {
      throw ArgumentError('Invalid property location.');
    }

    if (!radiusMeters.isFinite ||
        radiusMeters <= 0 ||
        radiusMeters > maximumRadiusMeters) {
      throw ArgumentError('Invalid search radius.');
    }

    if (limit != null && limit <= 0) {
      throw ArgumentError('Limit must be greater than zero.');
    }

    final results = <NearbyEstablishment>[];
    final seenIds = <String>{};

    for (final entry in establishments) {
      if (!entry.canDisplay) continue;

      if (category != null && entry.category != category) {
        continue;
      }

      if (essentialOnly && !entry.isEssential) {
        continue;
      }

      if (!entry.matchesSearch(query)) continue;

      final point = entry.point;

      if (point == null || !point.hasLocation) continue;

      final distance = calculateDistanceMeters(origin, point);

      if (distance > radiusMeters) continue;

      if (!seenIds.add(entry.id.trim())) continue;

      results.add(
        NearbyEstablishment(establishment: entry, distanceMeters: distance),
      );
    }

    results.sort((a, b) {
      final distanceComparison = a.distanceMeters.compareTo(b.distanceMeters);

      if (distanceComparison != 0) {
        return distanceComparison;
      }

      final nameComparison = a.establishment.name.toLowerCase().compareTo(
        b.establishment.name.toLowerCase(),
      );

      if (nameComparison != 0) return nameComparison;

      return a.establishment.id.compareTo(b.establishment.id);
    });

    return List.unmodifiable(limit == null ? results : results.take(limit));
  }

  List<NearbyEstablishment> findNearbyFromDirectory({
    required GeoPoint origin,
    double radiusMeters = defaultRadiusMeters,
    NeighborhoodCategory? category,
    bool essentialOnly = false,
    String query = '',
    int? limit,
  }) {
    return findNearby(
      origin: origin,
      establishments: OroquietaNeighborhoodDirectory.verifiedEntries,
      radiusMeters: radiusMeters,
      category: category,
      essentialOnly: essentialOnly,
      query: query,
      limit: limit,
    );
  }

  Map<NeighborhoodCategory, List<NearbyEstablishment>> groupByCategory(
    Iterable<NearbyEstablishment> establishments,
  ) {
    final grouped = <NeighborhoodCategory, List<NearbyEstablishment>>{};

    for (final item in establishments) {
      if (!item.isValid) continue;

      grouped
          .putIfAbsent(
            item.establishment.category,
            () => <NearbyEstablishment>[],
          )
          .add(item);
    }

    return Map.unmodifiable({
      for (final entry in grouped.entries)
        entry.key: List<NearbyEstablishment>.unmodifiable(entry.value),
    });
  }
}
