import 'package:url_launcher/url_launcher.dart';

import '../models/geo_point.dart';

enum PropertyTravelMode { walking, driving }

class PropertyDirectionsService {
  const PropertyDirectionsService();

  Uri buildDirectionsUri({
    required GeoPoint destination,
    PropertyTravelMode mode = PropertyTravelMode.walking,
  }) {
    if (!destination.hasLocation) {
      throw ArgumentError('Invalid property location.');
    }

    return Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': mode.name,
    });
  }

  Future<bool> openDirections({
    required GeoPoint destination,
    PropertyTravelMode mode = PropertyTravelMode.walking,
  }) async {
    if (!destination.hasLocation) {
      return false;
    }

    try {
      final uri = buildDirectionsUri(destination: destination, mode: mode);

      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
