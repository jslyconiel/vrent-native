import 'dart:typed_data';

class VideoValidationException implements Exception {
  final String message;

  const VideoValidationException(this.message);

  @override
  String toString() => message;
}

class VideoValidationService {
  static const int maximumFileBytes = 100 * 1024 * 1024;

  static const int minimumDurationSeconds = 1;
  static const int maximumDurationSeconds = 300;
  static const int maximumCaptionLength = 500;

  static const int minimumWidth = 240;
  static const int minimumHeight = 240;

  static const int maximumDimension = 4096;

  const VideoValidationService();

  void validateFile({required String fileName, required int fileSize}) {
    if (fileName.trim().isEmpty) {
      throw const VideoValidationException('Video filename is missing.');
    }

    if (!fileName.toLowerCase().endsWith('.mp4')) {
      throw const VideoValidationException('Only MP4 videos are supported.');
    }

    if (fileSize <= 0) {
      throw const VideoValidationException('The selected video is empty.');
    }

    if (fileSize > maximumFileBytes) {
      throw const VideoValidationException('Video must not exceed 100 MB.');
    }
  }

  void validateFileSignature(Uint8List bytes) {
    if (bytes.length < 16) {
      throw const VideoValidationException('Invalid MP4 video file.');
    }

    final signature = String.fromCharCodes(bytes.sublist(4, 8));

    if (signature != 'ftyp') {
      throw const VideoValidationException(
        'The selected file does not have '
        'a supported MP4 header.',
      );
    }
  }

  void validateMetadata({
    required Duration duration,
    required int width,
    required int height,
  }) {
    if (duration < const Duration(seconds: minimumDurationSeconds)) {
      throw const VideoValidationException(
        'Video must be at least one second long.',
      );
    }

    if (duration > const Duration(seconds: maximumDurationSeconds)) {
      throw const VideoValidationException(
        'Video must not exceed five minutes.',
      );
    }

    if (width < minimumWidth || height < minimumHeight) {
      throw const VideoValidationException('Video resolution is too low.');
    }

    if (width > maximumDimension || height > maximumDimension) {
      throw const VideoValidationException(
        'Video resolution exceeds the supported limit.',
      );
    }
  }

  String validateCaption(String caption) {
    final normalized = caption.trim();

    if (normalized.length > maximumCaptionLength) {
      throw const VideoValidationException(
        'Caption must not exceed 500 characters.',
      );
    }

    return normalized;
  }
}
