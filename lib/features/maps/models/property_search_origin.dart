import 'geo_point.dart';

enum PropertySearchOriginType { currentLocation, landmark }

class PropertySearchOrigin {
  final PropertySearchOriginType type;

  final GeoPoint point;

  final String label;

  final String? landmarkId;

  const PropertySearchOrigin._({
    required this.type,
    required this.point,
    required this.label,
    this.landmarkId,
  });

  factory PropertySearchOrigin.currentLocation({required GeoPoint point}) {
    if (!point.hasLocation) {
      throw ArgumentError('Valid current location is required.');
    }

    return PropertySearchOrigin._(
      type: PropertySearchOriginType.currentLocation,
      point: point,
      label: 'Current location',
    );
  }

  factory PropertySearchOrigin.landmark({
    required String landmarkId,
    required String name,
    required GeoPoint point,
  }) {
    if (landmarkId.trim().isEmpty) {
      throw ArgumentError('Landmark ID is required.');
    }

    if (name.trim().isEmpty) {
      throw ArgumentError('Landmark name is required.');
    }

    if (!point.hasLocation) {
      throw ArgumentError('Valid landmark coordinates are required.');
    }

    return PropertySearchOrigin._(
      type: PropertySearchOriginType.landmark,
      point: point,
      label: name.trim(),
      landmarkId: landmarkId.trim(),
    );
  }

  bool get isCurrentLocation =>
      type == PropertySearchOriginType.currentLocation;

  bool get isLandmark => type == PropertySearchOriginType.landmark;

  bool get isValid {
    if (!point.hasLocation || label.trim().isEmpty) {
      return false;
    }

    if (isLandmark) {
      return landmarkId != null && landmarkId!.trim().isNotEmpty;
    }

    return true;
  }

  String get displayLabel {
    if (isCurrentLocation) {
      return 'Near my current location';
    }

    return 'Near $label';
  }
}
