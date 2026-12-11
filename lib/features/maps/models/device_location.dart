import 'geo_point.dart';

class DeviceLocation {
  const DeviceLocation({
    required this.point,
    required this.accuracyMeters,
    required this.timestamp,
    this.altitudeMeters,
    this.isMocked = false,
  });

  final GeoPoint point;

  final double accuracyMeters;

  final DateTime timestamp;

  final double? altitudeMeters;

  final bool isMocked;

  double get latitude => point.latitude;

  double get longitude => point.longitude;

  bool get isValid {
    return point.isValid && accuracyMeters.isFinite && accuracyMeters >= 0;
  }

  bool get hasHighAccuracy {
    return isValid && accuracyMeters <= 20;
  }

  bool get hasGoodAccuracy {
    return isValid && accuracyMeters <= 50;
  }

  bool get hasLowAccuracy {
    return isValid && accuracyMeters > 100;
  }

  String get accuracyLabel {
    if (!isValid) {
      return 'Unknown accuracy';
    }

    if (accuracyMeters <= 20) {
      return 'High accuracy';
    }

    if (accuracyMeters <= 50) {
      return 'Good accuracy';
    }

    if (accuracyMeters <= 100) {
      return 'Moderate accuracy';
    }

    return 'Low accuracy';
  }

  String get formattedAccuracy {
    if (!isValid) {
      return 'Unavailable';
    }

    if (accuracyMeters >= 1000) {
      return '±${(accuracyMeters / 1000).toStringAsFixed(1)} km';
    }

    return '±${accuracyMeters.round()} m';
  }

  bool isFresh({
    Duration maximumAge = const Duration(minutes: 5),
    DateTime? now,
  }) {
    final age = (now ?? DateTime.now()).difference(timestamp);

    return !age.isNegative && age <= maximumAge;
  }

  String get formattedCoordinates => point.formattedCoordinates;
}
