import 'media_upload_progress.dart';

class MediaBatchResult {
  final List<MediaUploadProgress> items;

  MediaBatchResult({required List<MediaUploadProgress> items})
    : items = List.unmodifiable(items);

  int get totalItems => items.length;

  int get completedItems => items.where((item) => item.isCompleted).length;

  int get failedItems => items.where((item) => item.isFailed).length;

  int get cancelledItems => items.where((item) => item.isCancelled).length;

  int get remainingItems =>
      totalItems - completedItems - failedItems - cancelledItems;

  bool get allCompleted => items.isNotEmpty && completedItems == totalItems;

  bool get hasFailures => failedItems > 0;

  bool get hasCancelled => cancelledItems > 0;

  bool get hasSuccessfulUploads => completedItems > 0;

  int get totalBytes =>
      items.fold<int>(0, (total, item) => total + item.totalBytes);

  int get transferredBytes =>
      items.fold<int>(0, (total, item) => total + item.bytesSent);

  double get overallProgress {
    if (totalItems == 0) {
      return 0;
    }

    return completedItems / totalItems;
  }

  double get transferProgress {
    if (totalBytes <= 0) {
      return 0;
    }

    return (transferredBytes / totalBytes).clamp(0.0, 1.0).toDouble();
  }

  List<MediaUploadProgress> get successfulUploads =>
      List.unmodifiable(items.where((item) => item.isCompleted));

  List<MediaUploadProgress> get failedUploads =>
      List.unmodifiable(items.where((item) => item.isFailed));

  String get summary {
    if (allCompleted) {
      return '$completedItems of $totalItems '
          'files uploaded successfully.';
    }

    return '$completedItems completed, '
        '$failedItems failed, '
        '$cancelledItems cancelled.';
  }
}
