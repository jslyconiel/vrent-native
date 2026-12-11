import '../models/geo_point.dart';
import '../services/city_boundary_validator.dart';

class OroquietaCityBoundary {
  const OroquietaCityBoundary._();

  // Do not enable geographic enforcement until
  // verified administrative boundary data is installed.

  static const bool boundaryDataVerified = false;

  static const String source = '';

  static const String dataVersion = '';

  static const List<List<GeoPoint>> polygons = [];

  static CityBoundaryValidator get validator {
    return CityBoundaryValidator(
      polygons: boundaryDataVerified ? polygons : const [],
    );
  }

  static bool get isReady {
    return boundaryDataVerified && validator.isReady;
  }

  static CityBoundaryStatus validate(GeoPoint point) {
    return validator.validate(point);
  }

  static bool contains(GeoPoint point) {
    return validator.contains(point);
  }
}
