import 'geo_point.dart';
import 'nearby_landmark.dart';

class LandmarkDirectoryEntry {
  const LandmarkDirectoryEntry({
    required this.id,
    required this.name,
    required this.category,
    this.address = '',
    this.point,
    this.coordinatesVerified = false,
  });

  final String id;
  final String name;
  final LandmarkCategory category;
  final String address;
  final GeoPoint? point;
  final bool coordinatesVerified;

  bool get hasVerifiedLocation {
    return coordinatesVerified && (point?.hasLocation ?? false);
  }

  NearbyLandmark? toNearbyLandmark() {
    final location = point;

    if (!hasVerifiedLocation || location == null) {
      return null;
    }

    return NearbyLandmark(
      id: id,
      name: name,
      category: category,
      point: location,
      address: address,
    );
  }

  bool matchesSearch(String query) {
    final normalized = query.trim().toLowerCase();

    if (normalized.isEmpty) {
      return true;
    }

    final searchable = [name, category.label, address].join(' ').toLowerCase();

    return normalized.split(RegExp(r'\s+')).every(searchable.contains);
  }
}
