import '../../../models/room.dart';

class NearbyProperty {
  final Room room;

  final double distanceMeters;

  const NearbyProperty({required this.room, required this.distanceMeters});

  bool get isValid => distanceMeters.isFinite && distanceMeters >= 0;

  double get distanceKilometers => distanceMeters / 1000;

  bool get isVeryClose => isValid && distanceMeters <= 500;

  bool get isNearby => isValid && distanceMeters <= 1000;

  bool get hasAvailableSpaces => room.slotsAvailable > 0;

  String get formattedDistance {
    if (!isValid) {
      return 'Distance unavailable';
    }

    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }

    return '${distanceKilometers.toStringAsFixed(1)} km';
  }

  String get proximityLabel {
    if (!isValid) {
      return 'Unknown distance';
    }

    if (distanceMeters <= 500) {
      return 'Very close';
    }

    if (distanceMeters <= 1000) {
      return 'Nearby';
    }

    if (distanceMeters <= 3000) {
      return 'Within 3 km';
    }

    if (distanceMeters <= 5000) {
      return 'Within 5 km';
    }

    return 'Farther away';
  }
}
