import 'package:latlong2/latlong.dart';

import '../models/geo_point.dart';

class DistanceService {
  const DistanceService();

  double distanceInMeters({
    required GeoPoint origin,
    required GeoPoint destination,
  }) {
    _validatePoint(origin);
    _validatePoint(destination);

    const distance = Distance();

    return distance.as(
      LengthUnit.Meter,
      origin.toLatLng(),
      destination.toLatLng(),
    );
  }

  double distanceInKilometers({
    required GeoPoint origin,
    required GeoPoint destination,
  }) {
    return distanceInMeters(origin: origin, destination: destination) / 1000;
  }

  bool isWithinRadius({
    required GeoPoint origin,
    required GeoPoint destination,
    required double radiusKm,
  }) {
    if (!radiusKm.isFinite || radiusKm < 0) {
      throw ArgumentError('Search radius must be non-negative.');
    }

    final distance = distanceInKilometers(
      origin: origin,
      destination: destination,
    );

    return distance <= radiusKm;
  }

  String formatDistance(double meters) {
    _validateDistance(meters);

    if (meters < 1000) {
      return '${meters.round()} m';
    }

    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  int estimateWalkingMinutes(double meters) {
    _validateDistance(meters);

    const walkingSpeedMetersPerMinute = 80.0;

    return (meters / walkingSpeedMetersPerMinute).ceil();
  }

  int estimateDrivingMinutes(double meters) {
    _validateDistance(meters);

    const drivingSpeedMetersPerMinute = 400.0;

    return (meters / drivingSpeedMetersPerMinute).ceil();
  }

  String formatDuration(int minutes) {
    if (minutes < 0) {
      throw ArgumentError('Duration cannot be negative.');
    }

    if (minutes < 60) {
      return '$minutes min';
    }

    final hours = minutes ~/ 60;
    final remainingMinutes = minutes % 60;

    if (remainingMinutes == 0) {
      return '$hours hr';
    }

    return '$hours hr $remainingMinutes min';
  }

  void _validatePoint(GeoPoint point) {
    if (!point.isValid) {
      throw ArgumentError('Invalid geographic coordinates.');
    }
  }

  void _validateDistance(double meters) {
    if (!meters.isFinite || meters < 0) {
      throw ArgumentError('Distance must be finite and non-negative.');
    }
  }
}
