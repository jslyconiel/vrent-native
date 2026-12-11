import 'package:latlong2/latlong.dart';

class GeoPoint {
  const GeoPoint({required this.latitude, required this.longitude});

  final double latitude;

  final double longitude;

  bool get isValid {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
  }

  bool get isUnset => latitude == 0 && longitude == 0;

  bool get hasLocation => isValid && !isUnset;

  LatLng toLatLng() {
    if (!isValid) {
      throw const FormatException('Invalid geographic coordinates.');
    }

    return LatLng(latitude, longitude);
  }

  factory GeoPoint.fromLatLng(LatLng coordinates) {
    return GeoPoint(
      latitude: coordinates.latitude,
      longitude: coordinates.longitude,
    );
  }

  factory GeoPoint.fromMap(Map<String, dynamic> data) {
    final latitude = data['latitude'];
    final longitude = data['longitude'];

    if (latitude is! num || longitude is! num) {
      throw const FormatException('Missing geographic coordinates.');
    }

    final point = GeoPoint(
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
    );

    if (!point.isValid) {
      throw const FormatException('Invalid geographic coordinates.');
    }

    return point;
  }

  Map<String, double> toMap() {
    return {'latitude': latitude, 'longitude': longitude};
  }

  GeoPoint copyWith({double? latitude, double? longitude}) {
    return GeoPoint(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }

  String get formattedCoordinates {
    return '${latitude.toStringAsFixed(6)}, '
        '${longitude.toStringAsFixed(6)}';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is GeoPoint &&
            latitude == other.latitude &&
            longitude == other.longitude;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() {
    return 'GeoPoint($latitude, $longitude)';
  }
}
