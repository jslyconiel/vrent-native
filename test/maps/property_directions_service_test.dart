import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/services/property_directions_service.dart';

void main() {
  const service = PropertyDirectionsService();

  const destination = GeoPoint(latitude: 8.4859, longitude: 123.8078);

  group('PropertyDirectionsService', () {
    test('uses HTTPS', () {
      final uri = service.buildDirectionsUri(destination: destination);

      expect(uri.scheme, 'https');
    });

    test('uses Google Maps host', () {
      final uri = service.buildDirectionsUri(destination: destination);

      expect(uri.host, 'www.google.com');
    });

    test('uses directions endpoint', () {
      final uri = service.buildDirectionsUri(destination: destination);

      expect(uri.path, '/maps/dir/');
    });

    test('includes Maps API parameter', () {
      final uri = service.buildDirectionsUri(destination: destination);

      expect(uri.queryParameters['api'], '1');
    });

    test('includes correct destination', () {
      final uri = service.buildDirectionsUri(destination: destination);

      expect(uri.queryParameters['destination'], '8.4859,123.8078');
    });

    test('defaults to walking mode', () {
      final uri = service.buildDirectionsUri(destination: destination);

      expect(uri.queryParameters['travelmode'], 'walking');
    });

    test('supports driving mode', () {
      final uri = service.buildDirectionsUri(
        destination: destination,
        mode: PropertyTravelMode.driving,
      );

      expect(uri.queryParameters['travelmode'], 'driving');
    });

    test('does not expose user origin coordinates', () {
      final uri = service.buildDirectionsUri(destination: destination);

      expect(uri.queryParameters.containsKey('origin'), isFalse);
    });

    test('rejects missing coordinates', () {
      expect(
        () => service.buildDirectionsUri(
          destination: const GeoPoint(latitude: 0, longitude: 0),
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid latitude', () {
      expect(
        () => service.buildDirectionsUri(
          destination: const GeoPoint(latitude: 95, longitude: 123),
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid longitude', () {
      expect(
        () => service.buildDirectionsUri(
          destination: const GeoPoint(latitude: 8, longitude: 190),
        ),
        throwsArgumentError,
      );
    });

    test('rejects non-finite coordinates', () {
      expect(
        () => service.buildDirectionsUri(
          destination: const GeoPoint(latitude: double.nan, longitude: 123),
        ),
        throwsArgumentError,
      );
    });

    test('does not launch invalid destination', () async {
      final result = await service.openDirections(
        destination: const GeoPoint(latitude: 0, longitude: 0),
      );

      expect(result, isFalse);
    });
  });
}
