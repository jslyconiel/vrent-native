import 'package:flutter/foundation.dart';

import '../models/panorama_view_state.dart';

class PanoramaNavigationController extends ChangeNotifier {
  PanoramaNavigationController({
    PanoramaViewState initialState = const PanoramaViewState(),
  }) : _state = initialState;

  PanoramaViewState _state;

  bool _enabled = true;

  bool _disposed = false;

  PanoramaViewState get state => _state;

  bool get enabled => _enabled && !_disposed;

  double get longitude => _state.longitude;

  double get latitude => _state.latitude;

  double get zoom => _state.zoom;

  bool get canZoomIn => enabled && _state.canZoomIn;

  bool get canZoomOut => enabled && _state.canZoomOut;

  void setEnabled(bool value) {
    if (_disposed || _enabled == value) {
      return;
    }

    _enabled = value;

    notifyListeners();
  }

  void _update(PanoramaViewState next) {
    if (!enabled) {
      return;
    }

    if (_state.longitude == next.longitude &&
        _state.latitude == next.latitude &&
        _state.zoom == next.zoom) {
      return;
    }

    _state = next;

    notifyListeners();
  }

  void rotateLeft() {
    setView(longitude: _state.longitude - 15);
  }

  void rotateRight() {
    setView(longitude: _state.longitude + 15);
  }

  void lookUp() {
    setView(latitude: _state.latitude + 10);
  }

  void lookDown() {
    setView(latitude: _state.latitude - 10);
  }

  void zoomIn() {
    if (!canZoomIn) {
      return;
    }

    setView(zoom: _state.zoom + 0.25);
  }

  void zoomOut() {
    if (!canZoomOut) {
      return;
    }

    setView(zoom: _state.zoom - 0.25);
  }

  void setView({double? longitude, double? latitude, double? zoom}) {
    if (!enabled) {
      return;
    }

    final nextLongitude = longitude ?? _state.longitude;

    final nextLatitude = latitude ?? _state.latitude;

    final nextZoom = zoom ?? _state.zoom;

    if (!nextLongitude.isFinite ||
        !nextLatitude.isFinite ||
        !nextZoom.isFinite) {
      return;
    }

    final normalizedLongitude = ((nextLongitude % 360) + 360) % 360;

    final normalizedLatitude = nextLatitude.clamp(-85.0, 85.0).toDouble();

    final normalizedZoom = nextZoom.clamp(1.0, 3.0).toDouble();

    _update(
      PanoramaViewState(
        longitude: normalizedLongitude,
        latitude: normalizedLatitude,
        zoom: normalizedZoom,
      ),
    );
  }

  void reset() {
    _update(const PanoramaViewState());
  }

  @override
  void dispose() {
    _disposed = true;

    super.dispose();
  }
}
