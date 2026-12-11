import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/maps/models/device_location.dart';
import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/models/location_result.dart';
import 'package:vrent/features/maps/models/location_status.dart';

DeviceLocation createLocation({
  double accuracy = 10,
  double latitude = 7.0731,
  double longitude = 125.6128,
  DateTime? timestamp,
  bool isMocked = false,
}) {
  return DeviceLocation(
    point: GeoPoint(latitude: latitude, longitude: longitude),
    accuracyMeters: accuracy,
    timestamp: timestamp ?? DateTime.now(),
    isMocked: isMocked,
  );
}

void main() {
  group('DeviceLocation', () {
    test('accepts valid location', () {
      expect(createLocation().isValid, isTrue);
    });

    test('rejects invalid latitude', () {
      expect(createLocation(latitude: 100).isValid, isFalse);
    });

    test('rejects invalid longitude', () {
      expect(createLocation(longitude: 200).isValid, isFalse);
    });

    test('rejects negative accuracy', () {
      expect(createLocation(accuracy: -1).isValid, isFalse);
    });

    test('rejects infinite accuracy', () {
      expect(createLocation(accuracy: double.infinity).isValid, isFalse);
    });

    test('identifies high accuracy', () {
      final location = createLocation(accuracy: 15);

      expect(location.hasHighAccuracy, isTrue);
      expect(location.accuracyLabel, 'High accuracy');
    });

    test('identifies good accuracy', () {
      final location = createLocation(accuracy: 40);

      expect(location.hasGoodAccuracy, isTrue);
      expect(location.accuracyLabel, 'Good accuracy');
    });

    test('identifies moderate accuracy', () {
      expect(createLocation(accuracy: 80).accuracyLabel, 'Moderate accuracy');
    });

    test('identifies low accuracy', () {
      final location = createLocation(accuracy: 150);

      expect(location.hasLowAccuracy, isTrue);
      expect(location.accuracyLabel, 'Low accuracy');
    });

    test('formats accuracy in meters', () {
      expect(createLocation(accuracy: 25).formattedAccuracy, '±25 m');
    });

    test('formats accuracy in kilometers', () {
      expect(createLocation(accuracy: 1500).formattedAccuracy, '±1.5 km');
    });

    test('identifies fresh location', () {
      final now = DateTime(2026, 12, 9, 10);

      final location = createLocation(
        timestamp: now.subtract(const Duration(minutes: 2)),
      );

      expect(location.isFresh(now: now), isTrue);
    });

    test('identifies stale location', () {
      final now = DateTime(2026, 12, 9, 10);

      final location = createLocation(
        timestamp: now.subtract(const Duration(minutes: 10)),
      );

      expect(location.isFresh(now: now), isFalse);
    });

    test('rejects future timestamp as fresh', () {
      final now = DateTime(2026, 12, 9, 10);

      final location = createLocation(
        timestamp: now.add(const Duration(minutes: 1)),
      );

      expect(location.isFresh(now: now), isFalse);
    });

    test('preserves mocked location indicator', () {
      expect(createLocation(isMocked: true).isMocked, isTrue);
    });

    test('formats geographic coordinates', () {
      expect(createLocation().formattedCoordinates, '7.073100, 125.612800');
    });
  });

  group('LocationResult', () {
    test('creates successful result', () {
      final result = LocationResult.success(createLocation());

      expect(result.isSuccess, isTrue);
      expect(result.status, LocationStatus.available);
    });

    test('rejects invalid successful location', () {
      final result = LocationResult.success(createLocation(accuracy: -1));

      expect(result.isSuccess, isFalse);
      expect(result.status, LocationStatus.failed);
    });

    test('creates permission denied result', () {
      final result = LocationResult.failure(LocationStatus.permissionDenied);

      expect(result.isSuccess, isFalse);
      expect(result.location, isNull);
    });

    test('preserves custom error message', () {
      final result = LocationResult.failure(
        LocationStatus.failed,
        message: 'Custom error',
      );

      expect(result.message, 'Custom error');
    });

    test('identifies loading result', () {
      const result = LocationResult(status: LocationStatus.locating);

      expect(result.isLoading, isTrue);
    });
  });

  group('LocationStatus', () {
    test('checking status is loading', () {
      expect(LocationStatus.checking.isLoading, isTrue);
    });

    test('requesting permission is loading', () {
      expect(LocationStatus.requestingPermission.isLoading, isTrue);
    });

    test('available status is not loading', () {
      expect(LocationStatus.available.isLoading, isFalse);
    });

    test('disabled services require settings', () {
      expect(LocationStatus.serviceDisabled.requiresSettings, isTrue);
    });

    test('permanent denial requires settings', () {
      expect(LocationStatus.permissionDeniedForever.requiresSettings, isTrue);
    });

    test('ordinary denial allows retry', () {
      expect(LocationStatus.permissionDenied.requiresSettings, isFalse);
    });
  });
}
