import 'nearby_landmark.dart';

class LandmarkProximity {
  const LandmarkProximity({
    required this.landmark,
    required this.distanceMeters,
  });

  final NearbyLandmark landmark;
  final double distanceMeters;

  bool get isValid =>
      landmark.isValid && distanceMeters.isFinite && distanceMeters >= 0;

  double get distanceKilometers => distanceMeters / 1000;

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

    return 'Farther away';
  }

  bool get isVeryClose => isValid && distanceMeters <= 500;

  bool get isNearby => isValid && distanceMeters <= 1000;
}
