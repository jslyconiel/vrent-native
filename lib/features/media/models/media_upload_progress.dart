import 'media_api_models.dart';
import 'prepared_media.dart';

enum MediaUploadStage {
  queued,
  preparing,
  reserving,
  authorizing,
  uploading,
  verifying,
  completed,
  failed,
  cancelled,
}

extension MediaUploadStageExtension on MediaUploadStage {
  String get label {
    switch (this) {
      case MediaUploadStage.queued:
        return 'Waiting to upload';

      case MediaUploadStage.preparing:
        return 'Preparing photograph';

      case MediaUploadStage.reserving:
        return 'Reserving storage';

      case MediaUploadStage.authorizing:
        return 'Authorizing upload';

      case MediaUploadStage.uploading:
        return 'Uploading to cloud';

      case MediaUploadStage.verifying:
        return 'Verifying photograph';

      case MediaUploadStage.completed:
        return 'Upload completed';

      case MediaUploadStage.failed:
        return 'Upload failed';

      case MediaUploadStage.cancelled:
        return 'Upload cancelled';
    }
  }

  bool get isTerminal =>
      this == MediaUploadStage.completed ||
      this == MediaUploadStage.failed ||
      this == MediaUploadStage.cancelled;
}

class MediaUploadProgress {
  final PreparedMedia media;

  final MediaUploadStage stage;

  final int bytesSent;

  final int totalBytes;

  final String? sessionId;

  final String? mediaId;

  final String? errorMessage;

  final MediaUploadCompletion? completion;

  const MediaUploadProgress({
    required this.media,
    this.stage = MediaUploadStage.queued,
    this.bytesSent = 0,
    required this.totalBytes,
    this.sessionId,
    this.mediaId,
    this.errorMessage,
    this.completion,
  });

  factory MediaUploadProgress.initial(PreparedMedia media) {
    return MediaUploadProgress(media: media, totalBytes: media.fileSize);
  }

  bool get isCompleted => stage == MediaUploadStage.completed;

  bool get isFailed => stage == MediaUploadStage.failed;

  bool get isCancelled => stage == MediaUploadStage.cancelled;

  bool get isTerminal => stage.isTerminal;

  bool get isProcessing => !isTerminal && stage != MediaUploadStage.queued;

  bool get hasSession => sessionId != null && sessionId!.isNotEmpty;

  double get transferProgress {
    if (totalBytes <= 0) {
      return 0;
    }

    return (bytesSent / totalBytes).clamp(0.0, 1.0).toDouble();
  }

  int get percentage => (transferProgress * 100).round();

  double? get displayProgress {
    switch (stage) {
      case MediaUploadStage.queued:
        return 0;

      case MediaUploadStage.uploading:
        // The HTTP client reports completion, but not intermediate bytes.
        // Show an indeterminate indicator instead of a frozen 0%.
        return bytesSent == 0 ? null : transferProgress;

      case MediaUploadStage.completed:
        return 1;

      case MediaUploadStage.failed:
      case MediaUploadStage.cancelled:
        return transferProgress;

      default:
        return null;
    }
  }

  MediaUploadProgress copyWith({
    MediaUploadStage? stage,
    int? bytesSent,
    int? totalBytes,
    String? sessionId,
    String? mediaId,
    String? errorMessage,
    MediaUploadCompletion? completion,
  }) {
    return MediaUploadProgress(
      media: media,

      stage: stage ?? this.stage,

      bytesSent: bytesSent ?? this.bytesSent,

      totalBytes: totalBytes ?? this.totalBytes,

      sessionId: sessionId ?? this.sessionId,

      mediaId: mediaId ?? this.mediaId,

      errorMessage: errorMessage ?? this.errorMessage,

      completion: completion ?? this.completion,
    );
  }
}
