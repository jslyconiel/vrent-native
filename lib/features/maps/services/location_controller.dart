import 'package:flutter/foundation.dart';

import '../models/device_location.dart';
import '../models/location_result.dart';
import '../models/location_status.dart';
import 'location_service.dart';

class LocationController extends ChangeNotifier {
  LocationController({LocationService? service})
    : _service = service ?? const LocationService();

  final LocationService _service;

  LocationResult _result = const LocationResult(status: LocationStatus.idle);

  bool _busy = false;

  bool _disposed = false;

  int _requestId = 0;

  LocationResult get result => _result;

  LocationStatus get status => _result.status;

  DeviceLocation? get location => _result.location;

  bool get isLoading => _busy;

  bool get hasLocation => _result.isSuccess;

  void _update(LocationResult result) {
    if (_disposed) {
      return;
    }

    _result = result;

    notifyListeners();
  }

  Future<void> requestLocation() async {
    if (_disposed || _busy) {
      return;
    }

    _busy = true;

    final requestId = ++_requestId;

    _update(const LocationResult(status: LocationStatus.checking));

    try {
      final result = await _service.getCurrentLocation(
        onStatusChanged: (status) {
          if (_disposed || requestId != _requestId) {
            return;
          }

          _update(LocationResult(status: status));
        },
      );

      if (_disposed || requestId != _requestId) {
        return;
      }

      _busy = false;

      _update(result);
    } catch (_) {
      if (_disposed || requestId != _requestId) {
        return;
      }

      _busy = false;

      _update(const LocationResult(status: LocationStatus.failed));
    }
  }

  Future<bool> openSettings() async {
    if (_disposed) {
      return false;
    }

    if (status == LocationStatus.serviceDisabled) {
      return _service.openLocationSettings();
    }

    return _service.openAppSettings();
  }

  void clearLocation() {
    if (_disposed) {
      return;
    }

    // Ignore results from an earlier request.
    _requestId++;

    _busy = false;

    _update(const LocationResult(status: LocationStatus.idle));
  }

  @override
  void dispose() {
    _disposed = true;

    _requestId++;

    super.dispose();
  }
}
