class PanoramaViewState {
  final double longitude;
  final double latitude;
  final double zoom;

  static const double minimumZoom = 1.0;
  static const double maximumZoom = 3.0;

  const PanoramaViewState({
    this.longitude = 0,
    this.latitude = 0,
    this.zoom = 1,
  });

  factory PanoramaViewState.initial() {
    return const PanoramaViewState();
  }

  static double normalizeLongitude(double value) {
    if (!value.isFinite) {
      return 0;
    }

    return ((value % 360) + 360) % 360;
  }

  static double normalizeLatitude(double value) {
    if (!value.isFinite) {
      return 0;
    }

    return value.clamp(-85.0, 85.0).toDouble();
  }

  static double normalizeZoom(double value) {
    if (!value.isFinite) {
      return minimumZoom;
    }

    return value.clamp(minimumZoom, maximumZoom).toDouble();
  }

  double get heading => normalizeLongitude(longitude);

  String get formattedHeading => '${heading.round() % 360}°';

  String get direction {
    const directions = [
      'Front',
      'Front-right',
      'Right',
      'Back-right',
      'Back',
      'Back-left',
      'Left',
      'Front-left',
    ];

    final index = ((heading + 22.5) / 45).floor() % 8;

    return directions[index];
  }

  String get formattedZoom => '${zoom.toStringAsFixed(1)}×';

  bool get canZoomIn => zoom < maximumZoom;

  bool get canZoomOut => zoom > minimumZoom;

  PanoramaViewState rotateLeft({double degrees = 15}) {
    return copyWith(longitude: longitude - degrees);
  }

  PanoramaViewState rotateRight({double degrees = 15}) {
    return copyWith(longitude: longitude + degrees);
  }

  PanoramaViewState lookUp({double degrees = 10}) {
    return copyWith(latitude: latitude + degrees);
  }

  PanoramaViewState lookDown({double degrees = 10}) {
    return copyWith(latitude: latitude - degrees);
  }

  PanoramaViewState zoomIn() {
    return copyWith(zoom: zoom + 0.25);
  }

  PanoramaViewState zoomOut() {
    return copyWith(zoom: zoom - 0.25);
  }

  PanoramaViewState reset() {
    return PanoramaViewState.initial();
  }

  PanoramaViewState copyWith({
    double? longitude,
    double? latitude,
    double? zoom,
  }) {
    return PanoramaViewState(
      longitude: normalizeLongitude(longitude ?? this.longitude),
      latitude: normalizeLatitude(latitude ?? this.latitude),
      zoom: normalizeZoom(zoom ?? this.zoom),
    );
  }
}
