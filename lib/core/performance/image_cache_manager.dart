import 'package:material_ui/material_ui.dart';

import 'performance_config.dart';

abstract final class VRentImageCacheManager {
  static void configure() {
    final cache = PaintingBinding.instance.imageCache;

    cache.maximumSize = PerformanceConfig.imageCacheEntries;

    cache.maximumSizeBytes = PerformanceConfig.imageCacheBytes;
  }

  static void clearMemoryCache() {
    final cache = PaintingBinding.instance.imageCache;

    cache.clear();
    cache.clearLiveImages();
  }

  static int get cachedImages =>
      PaintingBinding.instance.imageCache.currentSize;

  static int get cachedBytes =>
      PaintingBinding.instance.imageCache.currentSizeBytes;

  static double get cachedMegabytes => cachedBytes / (1024 * 1024);
}
