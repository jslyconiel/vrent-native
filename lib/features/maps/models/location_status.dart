enum LocationStatus {
  idle,
  checking,
  requestingPermission,
  locating,
  available,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unsupported,
  timeout,
  failed,
}

extension LocationStatusExtension on LocationStatus {
  bool get isLoading {
    return this == LocationStatus.checking ||
        this == LocationStatus.requestingPermission ||
        this == LocationStatus.locating;
  }

  bool get isAvailable => this == LocationStatus.available;

  bool get requiresSettings {
    return this == LocationStatus.serviceDisabled ||
        this == LocationStatus.permissionDeniedForever;
  }

  String get title {
    switch (this) {
      case LocationStatus.idle:
        return 'Location not selected';

      case LocationStatus.checking:
        return 'Checking location services';

      case LocationStatus.requestingPermission:
        return 'Requesting location permission';

      case LocationStatus.locating:
        return 'Finding your location';

      case LocationStatus.available:
        return 'Location available';

      case LocationStatus.serviceDisabled:
        return 'Location services disabled';

      case LocationStatus.permissionDenied:
        return 'Location permission denied';

      case LocationStatus.permissionDeniedForever:
        return 'Location permission blocked';

      case LocationStatus.unsupported:
        return 'Location unavailable';

      case LocationStatus.timeout:
        return 'Location request timed out';

      case LocationStatus.failed:
        return 'Unable to determine location';
    }
  }

  String get message {
    switch (this) {
      case LocationStatus.idle:
        return 'Use your current location or select '
            'a location manually.';

      case LocationStatus.checking:
        return 'Checking whether location services '
            'are available.';

      case LocationStatus.requestingPermission:
        return 'Allow location access to discover '
            'nearby properties.';

      case LocationStatus.locating:
        return 'Please wait while your location '
            'is being determined.';

      case LocationStatus.available:
        return 'Your current location is ready to use.';

      case LocationStatus.serviceDisabled:
        return 'Enable location services on your '
            'device and try again.';

      case LocationStatus.permissionDenied:
        return 'Location access was denied. You can '
            'try again or choose a location manually.';

      case LocationStatus.permissionDeniedForever:
        return 'Allow location access in your device '
            'or browser settings.';

      case LocationStatus.unsupported:
        return 'Location services are not available '
            'in this environment.';

      case LocationStatus.timeout:
        return 'Your location could not be determined '
            'in time. Please try again.';

      case LocationStatus.failed:
        return 'Something went wrong while obtaining '
            'your location.';
    }
  }
}
