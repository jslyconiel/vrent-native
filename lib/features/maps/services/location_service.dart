import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../config/map_config.dart';
import '../models/device_location.dart';
import '../models/geo_point.dart';
import '../models/location_result.dart';
import '../models/location_status.dart';

class LocationService {
  const LocationService();

  Future<LocationResult> getCurrentLocation({
    ValueChanged<LocationStatus>? onStatusChanged,
  }) async {
    try {
      onStatusChanged?.call(LocationStatus.checking);

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        return LocationResult.failure(LocationStatus.serviceDisabled);
      }

      var permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        onStatusChanged?.call(LocationStatus.requestingPermission);

        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return LocationResult.failure(LocationStatus.permissionDenied);
      }

      if (permission == LocationPermission.deniedForever) {
        return LocationResult.failure(LocationStatus.permissionDeniedForever);
      }

      final permissionGranted =
          permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;

      if (!permissionGranted &&
          !(kIsWeb && permission == LocationPermission.unableToDetermine)) {
        return LocationResult.failure(LocationStatus.permissionDenied);
      }

      onStatusChanged?.call(LocationStatus.locating);

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: MapConfig.locationTimeout,
        ),
      );

      final location = DeviceLocation(
        point: GeoPoint(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
        accuracyMeters: position.accuracy,
        altitudeMeters: position.altitude,
        timestamp: position.timestamp,
        isMocked: position.isMocked,
      );

      return LocationResult.success(location);
    } on TimeoutException {
      return LocationResult.failure(LocationStatus.timeout);
    } on LocationServiceDisabledException {
      return LocationResult.failure(LocationStatus.serviceDisabled);
    } on PermissionDeniedException {
      return LocationResult.failure(LocationStatus.permissionDenied);
    } on UnsupportedError {
      return LocationResult.failure(LocationStatus.unsupported);
    } catch (_) {
      return LocationResult.failure(LocationStatus.failed);
    }
  }

  Future<bool> openLocationSettings() async {
    if (kIsWeb) {
      return false;
    }

    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }

  Future<bool> openAppSettings() async {
    if (kIsWeb) {
      return false;
    }

    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }
}
