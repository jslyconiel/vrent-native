abstract final class PerformanceConfig {
  static const int imageCacheEntries = 100;

  static const int imageCacheBytes = 64 * 1024 * 1024;

  static const int thumbnailWidth = 480;
  static const int propertyImageWidth = 960;
  static const int galleryImageWidth = 1600;

  static const int initialPageSize = 20;
  static const int maximumPageSize = 100;

  static const double listCacheExtent = 300;

  static const searchDebounce = Duration(milliseconds: 350);

  static const imageFadeDuration = Duration(milliseconds: 150);

  static int imageDecodeWidth({
    required double logicalWidth,
    required double devicePixelRatio,
    int maximumWidth = propertyImageWidth,
  }) {
    if (!logicalWidth.isFinite ||
        logicalWidth <= 0 ||
        !devicePixelRatio.isFinite ||
        devicePixelRatio <= 0 ||
        maximumWidth <= 0) {
      throw ArgumentError('Invalid image dimensions');
    }

    final pixels = logicalWidth * devicePixelRatio;

    if (!pixels.isFinite || pixels >= maximumWidth) {
      return maximumWidth;
    }

    return pixels.ceil().clamp(1, maximumWidth).toInt();
  }

  static int normalizePageSize(int requested) {
    return requested.clamp(1, maximumPageSize).toInt();
  }
}
