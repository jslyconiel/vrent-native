import 'package:latlong2/latlong.dart';

abstract final class MapConfig {
  // Development map provider.
  static const String tileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  static const String attribution = String.fromEnvironment(
    'MAP_ATTRIBUTION',
    defaultValue: '© OpenStreetMap contributors',
  );

  static const String attributionUrl = String.fromEnvironment(
    'MAP_ATTRIBUTION_URL',
    defaultValue: 'https://www.openstreetmap.org/copyright',
  );

  // Replace with the actual Android application ID
  // if your project uses a different identifier.
  static const String userAgentPackageName = String.fromEnvironment(
    'MAP_APP_ID',
    defaultValue: 'com.vrent.app',
  );

  // Default map center: Davao City, Philippines.
  static const LatLng defaultCenter = LatLng(8.4859, 123.8078);

  static const double defaultZoom = 13;

  static const double minimumZoom = 3;

  static const double maximumZoom = 19;

  static const double propertyZoom = 17;

  static const double locationZoom = 16;

  static const double defaultSearchRadiusKm = 5;

  static const double minimumSearchRadiusKm = 0.5;

  static const double maximumSearchRadiusKm = 25;

  static const int maximumVisibleMarkers = 200;

  static const Duration locationTimeout = Duration(seconds: 20);

  static const List<double> searchRadiusOptions = [0.5, 1, 2, 3, 5, 10, 15, 25];
}
