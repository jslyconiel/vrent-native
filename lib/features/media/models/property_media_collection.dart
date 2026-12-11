import 'property_media.dart';

class PropertyMediaCollection {
  final List<PropertyMedia> items;

  PropertyMediaCollection({required List<PropertyMedia> items})
    : items = List.unmodifiable(items);

  factory PropertyMediaCollection.empty() {
    return PropertyMediaCollection(items: const []);
  }

  // ========================================
  // GENERAL STATISTICS
  // ========================================

  int get totalItems => items.length;

  bool get isEmpty => items.isEmpty;

  bool get isNotEmpty => items.isNotEmpty;

  // ========================================
  // MEDIA STATUS
  // ========================================

  List<PropertyMedia> get readyItems => _filter((item) => item.isReady);

  List<PropertyMedia> get pendingItems => _filter((item) => item.isPending);

  List<PropertyMedia> get processingItems =>
      _filter((item) => item.isProcessing);

  List<PropertyMedia> get failedItems => _filter((item) => item.isFailed);

  List<PropertyMedia> get deletingItems => _filter((item) => item.isDeleting);

  List<PropertyMedia> get deletedItems => _filter((item) => item.isDeleted);

  List<PropertyMedia> get visibleItems => _filter((item) => !item.isDeleted);

  // ========================================
  // MEDIA TYPES
  // ========================================

  List<PropertyMedia> get photographs =>
      _filter((item) => item.isImage && !item.isDeleted);

  List<PropertyMedia> get videos =>
      _filter((item) => item.isVideo && !item.isDeleted);

  List<PropertyMedia> get panoramas =>
      _filter((item) => item.isPanorama && !item.isDeleted);

  // ========================================
  // PUBLISHED MEDIA
  // ========================================

  List<PropertyMedia> get readyPhotographs =>
      _filter((item) => item.isImage && item.isReady);

  List<PropertyMedia> get readyVideos =>
      _filter((item) => item.isVideo && item.isReady);

  List<PropertyMedia> get readyPanoramas =>
      _filter((item) => item.isPanorama && item.isReady);

  // ========================================
  // COUNTS
  // ========================================

  int get photographCount => photographs.length;

  int get videoCount => videos.length;

  int get panoramaCount => panoramas.length;

  int get readyCount => readyItems.length;

  int get pendingCount => pendingItems.length;

  int get processingCount => processingItems.length;

  int get failedCount => failedItems.length;

  int get activeUploadCount => pendingCount + processingCount;

  bool get hasActiveUploads => activeUploadCount > 0;

  bool get hasFailedUploads => failedCount > 0;

  bool get hasReadyMedia => readyCount > 0;

  // ========================================
  // COVER PHOTOGRAPH
  // ========================================

  PropertyMedia? get selectedCover {
    for (final item in readyPhotographs) {
      if (item.isCover) {
        return item;
      }
    }

    return null;
  }

  PropertyMedia? get coverPhotograph {
    final selected = selectedCover;

    if (selected != null) {
      return selected;
    }

    final photos = readyPhotographs;

    if (photos.isEmpty) {
      return null;
    }

    return photos.first;
  }

  bool get hasCover => coverPhotograph != null;

  bool get hasSelectedCover => selectedCover != null;

  // ========================================
  // FINALIZED MEDIA SIZE
  // ========================================

  int get readyBytes =>
      readyItems.fold<int>(0, (total, item) => total + item.fileSize);

  double get readyMegabytes => readyBytes / (1024 * 1024);

  String get formattedReadySize => formatBytes(readyBytes);

  // ========================================
  // FILTER MEDIA
  // ========================================

  List<PropertyMedia> byType(PropertyMediaType type, {bool readyOnly = false}) {
    return _filter(
      (item) =>
          item.type == type && !item.isDeleted && (!readyOnly || item.isReady),
    );
  }

  List<PropertyMedia> byStatus(PropertyMediaStatus status) {
    return _filter((item) => item.status == status);
  }

  PropertyMedia? findById(String id) {
    for (final item in items) {
      if (item.id == id) {
        return item;
      }
    }

    return null;
  }

  List<PropertyMedia> search(String query) {
    final normalized = query.trim().toLowerCase();

    if (normalized.isEmpty) {
      return visibleItems;
    }

    return _filter(
      (item) =>
          !item.isDeleted &&
          (item.fileName.toLowerCase().contains(normalized) ||
              item.caption.toLowerCase().contains(normalized)),
    );
  }

  List<PropertyMedia> _filter(bool Function(PropertyMedia) predicate) {
    return List.unmodifiable(items.where(predicate));
  }

  static String formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KiB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MiB';
  }
}
