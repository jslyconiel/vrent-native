import 'dart:math' as math;

import '../../../models/room.dart';
import '../models/geo_point.dart';
import '../models/nearby_property.dart';

class NearbyPropertyService {
  const NearbyPropertyService();

  static const double earthRadiusMeters = 6371000;

  static const double defaultRadiusMeters = 3000;

  static const double maximumRadiusMeters = 30000;

  static const String supportedCity = 'Oroquieta City';

  // ==========================================
  // DISTANCE CALCULATION
  // ==========================================

  double _toRadians(double degrees) {
    return degrees * math.pi / 180;
  }

  double calculateDistanceMeters(GeoPoint origin, GeoPoint destination) {
    if (!origin.hasLocation || !destination.hasLocation) {
      throw ArgumentError('Valid geographic coordinates are required.');
    }

    final latitude1 = _toRadians(origin.latitude);

    final latitude2 = _toRadians(destination.latitude);

    final latitudeDifference = _toRadians(
      destination.latitude - origin.latitude,
    );

    final longitudeDifference = _toRadians(
      destination.longitude - origin.longitude,
    );

    final latitudeSin = math.sin(latitudeDifference / 2);

    final longitudeSin = math.sin(longitudeDifference / 2);

    final a =
        latitudeSin * latitudeSin +
        math.cos(latitude1) * math.cos(latitude2) * longitudeSin * longitudeSin;

    final safeA = a.clamp(0.0, 1.0).toDouble();

    final c = 2 * math.atan2(math.sqrt(safeA), math.sqrt(1 - safeA));

    return earthRadiusMeters * c;
  }

  // ==========================================
  // PROPERTY ELIGIBILITY
  // ==========================================

  bool isEligibleProperty(
    Room room, {
    bool availableOnly = false,
    bool verifiedOwnersOnly = false,
  }) {
    if (room.id.trim().isEmpty) {
      return false;
    }

    if (!room.isPublished) {
      return false;
    }

    if (room.isRestricted) {
      return false;
    }

    if (room.city != supportedCity) {
      return false;
    }

    if (!room.price.isFinite || room.price <= 0) {
      return false;
    }

    if (availableOnly && room.slotsAvailable <= 0) {
      return false;
    }

    if (verifiedOwnersOnly && !room.ownerVerified) {
      return false;
    }

    final point = GeoPoint(latitude: room.latitude, longitude: room.longitude);

    return point.hasLocation;
  }

  // ==========================================
  // FIND NEARBY PROPERTIES
  // ==========================================

  List<NearbyProperty> findNearby({
    required GeoPoint origin,
    required Iterable<Room> properties,
    double radiusMeters = defaultRadiusMeters,
    bool availableOnly = false,
    bool verifiedOwnersOnly = false,
    double? maximumPrice,
    String? propertyType,
    int? limit,
  }) {
    if (!origin.hasLocation) {
      throw ArgumentError('A valid search location is required.');
    }

    if (!radiusMeters.isFinite ||
        radiusMeters <= 0 ||
        radiusMeters > maximumRadiusMeters) {
      throw ArgumentError('Invalid nearby search radius.');
    }

    if (maximumPrice != null && (!maximumPrice.isFinite || maximumPrice <= 0)) {
      throw ArgumentError('Invalid maximum price.');
    }

    if (limit != null && limit <= 0) {
      throw ArgumentError('The result limit must be positive.');
    }

    final normalizedType = propertyType?.trim().toLowerCase();

    final results = <NearbyProperty>[];

    final seenIds = <String>{};

    for (final room in properties) {
      if (!isEligibleProperty(
        room,
        availableOnly: availableOnly,
        verifiedOwnersOnly: verifiedOwnersOnly,
      )) {
        continue;
      }

      if (maximumPrice != null && room.price > maximumPrice) {
        continue;
      }

      if (normalizedType != null &&
          normalizedType.isNotEmpty &&
          normalizedType != 'all' &&
          room.type.trim().toLowerCase() != normalizedType) {
        continue;
      }

      final destination = GeoPoint(
        latitude: room.latitude,
        longitude: room.longitude,
      );

      final distance = calculateDistanceMeters(origin, destination);

      if (distance > radiusMeters) {
        continue;
      }

      if (!seenIds.add(room.id)) {
        continue;
      }

      results.add(NearbyProperty(room: room, distanceMeters: distance));
    }

    results.sort((a, b) {
      final comparison = a.distanceMeters.compareTo(b.distanceMeters);

      if (comparison != 0) {
        return comparison;
      }

      return a.room.id.compareTo(b.room.id);
    });

    if (limit != null) {
      return List<NearbyProperty>.unmodifiable(results.take(limit));
    }

    return List<NearbyProperty>.unmodifiable(results);
  }
}
