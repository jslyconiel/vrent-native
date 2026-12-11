import '../models/geo_point.dart';

enum CityBoundaryStatus {
  inside,
  outside,
  invalidCoordinates,
  boundaryUnavailable,
}

class CityBoundaryValidator {
  CityBoundaryValidator({required List<List<GeoPoint>> polygons})
    : _polygons = List.unmodifiable(
        polygons.map((polygon) => List<GeoPoint>.unmodifiable(polygon)),
      );

  final List<List<GeoPoint>> _polygons;

  static const double _epsilon = 0.000000001;

  bool get isReady {
    if (_polygons.isEmpty) {
      return false;
    }

    return _polygons.every(
      (polygon) =>
          polygon.length >= 3 &&
          polygon.every((point) => point.hasLocation) &&
          _hasArea(polygon),
    );
  }

  bool _hasArea(List<GeoPoint> polygon) {
    double area = 0;

    for (int i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[(i + 1) % polygon.length];

      area += a.longitude * b.latitude - b.longitude * a.latitude;
    }

    return area.abs() > _epsilon;
  }

  CityBoundaryStatus validate(GeoPoint point) {
    if (!point.hasLocation) {
      return CityBoundaryStatus.invalidCoordinates;
    }

    if (!isReady) {
      return CityBoundaryStatus.boundaryUnavailable;
    }

    for (final polygon in _polygons) {
      if (_containsPoint(point, polygon)) {
        return CityBoundaryStatus.inside;
      }
    }

    return CityBoundaryStatus.outside;
  }

  bool contains(GeoPoint point) {
    return validate(point) == CityBoundaryStatus.inside;
  }

  bool _isOnSegment(GeoPoint point, GeoPoint a, GeoPoint b) {
    final dx = b.longitude - a.longitude;
    final dy = b.latitude - a.latitude;

    final px = point.longitude - a.longitude;
    final py = point.latitude - a.latitude;

    final lengthSquared = dx * dx + dy * dy;

    if (lengthSquared <= _epsilon * _epsilon) {
      return px.abs() <= _epsilon && py.abs() <= _epsilon;
    }

    final cross = px * dy - py * dx;

    if (cross.abs() > _epsilon) {
      return false;
    }

    final dot = px * dx + py * dy;

    return dot >= -_epsilon && dot <= lengthSquared + _epsilon;
  }

  bool _containsPoint(GeoPoint point, List<GeoPoint> polygon) {
    bool inside = false;

    final x = point.longitude;
    final y = point.latitude;

    int j = polygon.length - 1;

    for (int i = 0; i < polygon.length; i++) {
      final a = polygon[i];
      final b = polygon[j];

      if (_isOnSegment(point, a, b)) {
        return true;
      }

      final crossesLatitude = (a.latitude > y) != (b.latitude > y);

      if (crossesLatitude) {
        final intersection =
            (b.longitude - a.longitude) *
                (y - a.latitude) /
                (b.latitude - a.latitude) +
            a.longitude;

        if (x < intersection) {
          inside = !inside;
        }
      }

      j = i;
    }

    return inside;
  }

  String messageFor(CityBoundaryStatus status) {
    switch (status) {
      case CityBoundaryStatus.inside:
        return 'Location is within Oroquieta City.';

      case CityBoundaryStatus.outside:
        return 'Select a location within Oroquieta City.';

      case CityBoundaryStatus.invalidCoordinates:
        return 'The selected coordinates are invalid.';

      case CityBoundaryStatus.boundaryUnavailable:
        return 'City boundary verification is unavailable.';
    }
  }
}
