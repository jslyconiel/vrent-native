import 'geo_point.dart';

enum PropertyLocationSource { manual, gps, existing }

class PropertyLocationSelection {
  const PropertyLocationSelection({
    required this.point,
    required this.source,
    this.accuracyMeters,
  });

  final GeoPoint point;

  final PropertyLocationSource source;

  final double? accuracyMeters;

  double get latitude => point.latitude;

  double get longitude => point.longitude;

  bool get isValid {
    final accuracy = accuracyMeters;

    return point.hasLocation &&
        (accuracy == null || (accuracy.isFinite && accuracy >= 0));
  }

  bool get isFromGps => source == PropertyLocationSource.gps;

  bool get isManual => source == PropertyLocationSource.manual;

  bool get requiresAccuracyWarning =>
      isFromGps && accuracyMeters != null && accuracyMeters! > 100;

  String get sourceLabel {
    switch (source) {
      case PropertyLocationSource.manual:
        return 'Manually selected';

      case PropertyLocationSource.gps:
        return 'Current GPS location';

      case PropertyLocationSource.existing:
        return 'Existing property location';
    }
  }

  String get formattedCoordinates => point.formattedCoordinates;

  Map<String, double> toMap() {
    if (!isValid) {
      throw const FormatException('Invalid property location.');
    }

    return point.toMap();
  }
}
