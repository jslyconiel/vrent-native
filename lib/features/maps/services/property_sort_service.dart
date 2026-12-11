import '../../../models/room.dart';

import '../models/geo_point.dart';
import '../models/nearby_property.dart';
import '../models/property_sort_option.dart';

import 'nearby_property_service.dart';

class PropertySortService {
  const PropertySortService();

  static const NearbyPropertyService _nearbyService = NearbyPropertyService();

  // ==========================================
  // CALCULATE PROPERTY DISTANCE
  // ==========================================

  double? distanceFrom({required GeoPoint origin, required Room room}) {
    if (!origin.hasLocation) {
      return null;
    }

    final destination = GeoPoint(
      latitude: room.latitude,
      longitude: room.longitude,
    );

    if (!destination.hasLocation) {
      return null;
    }

    return _nearbyService.calculateDistanceMeters(origin, destination);
  }

  // ==========================================
  // SORT STANDARD PROPERTY LIST
  // ==========================================

  List<Room> sortProperties({
    required Iterable<Room> properties,
    PropertySortOption option = PropertySortOption.defaultOption,
    GeoPoint? origin,
  }) {
    final results = List<Room>.of(properties);

    final hasLocation = origin != null && origin.hasLocation;

    final effectiveOption = option.resolve(hasLocation: hasLocation);

    final distances = <Room, double?>{};

    if (effectiveOption == PropertySortOption.nearest && origin != null) {
      for (final room in results) {
        distances[room] = distanceFrom(origin: origin, room: room);
      }
    }

    results.sort((a, b) {
      return _compare(
        a,
        b,
        effectiveOption,
        distanceA: distances[a],
        distanceB: distances[b],
      );
    });

    return List<Room>.unmodifiable(results);
  }

  // ==========================================
  // SORT NEARBY PROPERTY RESULTS
  // ==========================================

  List<NearbyProperty> sortNearbyProperties({
    required Iterable<NearbyProperty> properties,
    PropertySortOption option = PropertySortOption.nearest,
  }) {
    final results = List<NearbyProperty>.of(properties);

    results.sort((a, b) {
      return _compare(
        a.room,
        b.room,
        option,
        distanceA: a.isValid ? a.distanceMeters : null,
        distanceB: b.isValid ? b.distanceMeters : null,
      );
    });

    return List<NearbyProperty>.unmodifiable(results);
  }

  // ==========================================
  // COMPARE PROPERTIES
  // ==========================================

  int _compare(
    Room a,
    Room b,
    PropertySortOption option, {
    double? distanceA,
    double? distanceB,
  }) {
    int comparison;

    switch (option) {
      case PropertySortOption.nearest:
        comparison = _compareDistances(distanceA, distanceB);
        break;

      case PropertySortOption.lowestPrice:
        comparison = _comparePrices(a.price, b.price);
        break;

      case PropertySortOption.highestPrice:
        comparison = _comparePrices(a.price, b.price, descending: true);
        break;

      case PropertySortOption.mostAvailable:
        comparison = b.slotsAvailable.compareTo(a.slotsAvailable);
        break;

      case PropertySortOption.alphabetical:
        comparison = _compareNames(a, b);
        break;

      case PropertySortOption.verifiedFirst:
        comparison = _compareVerifiedOwners(a, b);
        break;
    }

    if (comparison != 0) {
      return comparison;
    }

    // Consistent ordering when two properties
    // have the same primary sorting value.
    final nameComparison = _compareNames(a, b);

    if (nameComparison != 0) {
      return nameComparison;
    }

    return a.id.compareTo(b.id);
  }

  // ==========================================
  // DISTANCE COMPARISON
  // ==========================================

  int _compareDistances(double? a, double? b) {
    final validA = a != null && a.isFinite && a >= 0;

    final validB = b != null && b.isFinite && b >= 0;

    if (!validA && !validB) {
      return 0;
    }

    if (!validA) {
      return 1;
    }

    if (!validB) {
      return -1;
    }

    return a.compareTo(b);
  }

  // ==========================================
  // PRICE COMPARISON
  // ==========================================

  int _comparePrices(double a, double b, {bool descending = false}) {
    final validA = a.isFinite && a > 0;

    final validB = b.isFinite && b > 0;

    if (!validA && !validB) {
      return 0;
    }

    if (!validA) {
      return 1;
    }

    if (!validB) {
      return -1;
    }

    return descending ? b.compareTo(a) : a.compareTo(b);
  }

  // ==========================================
  // ALPHABETICAL COMPARISON
  // ==========================================

  int _compareNames(Room a, Room b) {
    return a.title.trim().toLowerCase().compareTo(b.title.trim().toLowerCase());
  }

  // ==========================================
  // VERIFIED OWNER COMPARISON
  // ==========================================

  int _compareVerifiedOwners(Room a, Room b) {
    if (a.ownerVerified == b.ownerVerified) {
      return 0;
    }

    return a.ownerVerified ? -1 : 1;
  }
}
