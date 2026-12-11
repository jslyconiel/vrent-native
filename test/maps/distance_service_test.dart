import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/services/distance_service.dart';

void main() {
  const service = DistanceService();

  const origin = GeoPoint(latitude: 7.0731, longitude: 125.6128);

  const nearby = GeoPoint(latitude: 7.0821, longitude: 125.6128);

  group('DistanceService', () {
    test('same coordinates return zero distance', () {
      expect(service.distanceInMeters(origin: origin, destination: origin), 0);
    });

    test('calculates geographic distance', () {
      final distance = service.distanceInMeters(
        origin: origin,
        destination: nearby,
      );

      expect(distance, closeTo(1000, 30));
    });

    test('converts distance to kilometers', () {
      final distance = service.distanceInKilometers(
        origin: origin,
        destination: nearby,
      );

      expect(distance, closeTo(1, 0.03));
    });

    test('accepts point within radius', () {
      expect(
        service.isWithinRadius(
          origin: origin,
          destination: nearby,
          radiusKm: 2,
        ),
        isTrue,
      );
    });

    test('rejects point outside radius', () {
      expect(
        service.isWithinRadius(
          origin: origin,
          destination: nearby,
          radiusKm: 0.5,
        ),
        isFalse,
      );
    });

    test('rejects negative radius', () {
      expect(
        () => service.isWithinRadius(
          origin: origin,
          destination: nearby,
          radiusKm: -1,
        ),
        throwsArgumentError,
      );
    });

    test('rejects invalid coordinates', () {
      expect(
        () => service.distanceInMeters(
          origin: const GeoPoint(latitude: 100, longitude: 125),
          destination: nearby,
        ),
        throwsArgumentError,
      );
    });

    test('formats distance in meters', () {
      expect(service.formatDistance(850), '850 m');
    });

    test('formats distance in kilometers', () {
      expect(service.formatDistance(1500), '1.5 km');
    });

    test('estimates walking duration', () {
      expect(service.estimateWalkingMinutes(800), 10);
    });

    test('estimates driving duration', () {
      expect(service.estimateDrivingMinutes(4000), 10);
    });

    test('formats minutes', () {
      expect(service.formatDuration(15), '15 min');
    });

    test('formats hours and minutes', () {
      expect(service.formatDuration(75), '1 hr 15 min');
    });

    test('formats exact hours', () {
      expect(service.formatDuration(120), '2 hr');
    });

    test('rejects negative distance', () {
      expect(() => service.formatDistance(-100), throwsArgumentError);
    });

    test('rejects infinite distance', () {
      expect(
        () => service.estimateWalkingMinutes(double.infinity),
        throwsArgumentError,
      );
    });
  });
}
