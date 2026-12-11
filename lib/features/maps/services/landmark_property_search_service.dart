import '../../../models/room.dart';

import '../models/landmark_directory_entry.dart';
import '../models/nearby_property.dart';
import '../models/nearby_search_radius.dart';
import '../models/property_search_origin.dart';
import '../models/property_sort_option.dart';

import 'nearby_property_service.dart';
import 'property_sort_service.dart';

class LandmarkPropertySearchService {
  const LandmarkPropertySearchService();

  static const NearbyPropertyService _nearbyService = NearbyPropertyService();

  static const PropertySortService _sortService = PropertySortService();

  // ==========================================
  // LANDMARK ELIGIBILITY
  // ==========================================

  bool canUseLandmark(LandmarkDirectoryEntry landmark) {
    final point = landmark.point;

    return landmark.id.trim().isNotEmpty &&
        landmark.name.trim().isNotEmpty &&
        landmark.hasVerifiedLocation &&
        point != null &&
        point.hasLocation;
  }

  List<LandmarkDirectoryEntry> availableLandmarks(
    Iterable<LandmarkDirectoryEntry> landmarks,
  ) {
    final results = <LandmarkDirectoryEntry>[];

    final seenIds = <String>{};

    for (final landmark in landmarks) {
      if (!canUseLandmark(landmark)) {
        continue;
      }

      if (!seenIds.add(landmark.id)) {
        continue;
      }

      results.add(landmark);
    }

    results.sort((a, b) {
      final comparison = a.name.trim().toLowerCase().compareTo(
        b.name.trim().toLowerCase(),
      );

      if (comparison != 0) {
        return comparison;
      }

      return a.id.compareTo(b.id);
    });

    return List<LandmarkDirectoryEntry>.unmodifiable(results);
  }

  // ==========================================
  // SEARCH LANDMARK DIRECTORY
  // ==========================================

  List<LandmarkDirectoryEntry> searchLandmarks({
    required Iterable<LandmarkDirectoryEntry> landmarks,
    String query = '',
  }) {
    final normalizedQuery = query.trim();

    final available = availableLandmarks(landmarks);

    if (normalizedQuery.isEmpty) {
      return available;
    }

    return List<LandmarkDirectoryEntry>.unmodifiable(
      available.where((landmark) => landmark.matchesSearch(normalizedQuery)),
    );
  }

  // ==========================================
  // CREATE SEARCH ORIGIN
  // ==========================================

  PropertySearchOrigin createOrigin(LandmarkDirectoryEntry landmark) {
    final point = landmark.point;

    if (!canUseLandmark(landmark) || point == null) {
      throw StateError(
        'This landmark does not have verified '
        'location coordinates.',
      );
    }

    return PropertySearchOrigin.landmark(
      landmarkId: landmark.id,
      name: landmark.name,
      point: point,
    );
  }

  // ==========================================
  // SEARCH NEAR A LANDMARK
  // ==========================================

  List<NearbyProperty> findNearLandmark({
    required LandmarkDirectoryEntry landmark,
    required Iterable<Room> properties,
    NearbySearchRadius radius = NearbySearchRadius.defaultRadius,
    PropertySortOption sortOption = PropertySortOption.nearest,
    bool availableOnly = false,
    bool verifiedOwnersOnly = false,
    double? maximumPrice,
    String? propertyType,
    int? limit,
  }) {
    final origin = createOrigin(landmark);

    return findNearOrigin(
      origin: origin,
      properties: properties,
      radius: radius,
      sortOption: sortOption,
      availableOnly: availableOnly,
      verifiedOwnersOnly: verifiedOwnersOnly,
      maximumPrice: maximumPrice,
      propertyType: propertyType,
      limit: limit,
    );
  }

  // ==========================================
  // SEARCH USING GPS OR LANDMARK ORIGIN
  // ==========================================

  List<NearbyProperty> findNearOrigin({
    required PropertySearchOrigin origin,
    required Iterable<Room> properties,
    NearbySearchRadius radius = NearbySearchRadius.defaultRadius,
    PropertySortOption sortOption = PropertySortOption.nearest,
    bool availableOnly = false,
    bool verifiedOwnersOnly = false,
    double? maximumPrice,
    String? propertyType,
    int? limit,
  }) {
    if (!origin.isValid) {
      throw ArgumentError('A valid search origin is required.');
    }

    if (limit != null && limit <= 0) {
      throw ArgumentError('Result limit must be positive.');
    }

    final nearby = _nearbyService.findNearby(
      origin: origin.point,
      properties: properties,
      radiusMeters: radius.meters,
      availableOnly: availableOnly,
      verifiedOwnersOnly: verifiedOwnersOnly,
      maximumPrice: maximumPrice,
      propertyType: propertyType,
    );

    final sorted = _sortService.sortNearbyProperties(
      properties: nearby,
      option: sortOption,
    );

    if (limit == null) {
      return sorted;
    }

    return List<NearbyProperty>.unmodifiable(sorted.take(limit));
  }
}
