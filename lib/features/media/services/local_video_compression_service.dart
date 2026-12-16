import 'package:image_picker/image_picker.dart';
import 'package:video_compress/video_compress.dart';

class LocalVideoCompressionException implements Exception {
  final String message;

  final bool cancelled;

  const LocalVideoCompressionException(this.message, {this.cancelled = false});

  @override
  String toString() => message;
}

class LocalVideoCompressionService {
  static const int maximumCompressedBytes = 50 * 1024 * 1024;

  bool _compressing = false;

  bool get isCompressing => _compressing;

  Future<void> cancel() async {
    if (!_compressing) return;
    await VideoCompress.cancelCompression();
  }

  Future<XFile> compress(
    XFile source, {
    void Function(double progress)? onProgress,
  }) async {
    if (_compressing) {
      throw const LocalVideoCompressionException(
        'Another video is already being compressed.',
      );
    }

    _compressing = true;

    final subscription = onProgress == null
        ? null
        : VideoCompress.compressProgress$.subscribe((value) {
            final progress = value.isNaN
                ? 0.0
                : value.clamp(0.0, 1.0).toDouble();

            onProgress(progress);
          });

    try {
      final medium = await _compressOnce(
        source,
        quality: VideoQuality.MediumQuality,
        frameRate: 30,
      );

      if (await medium.length() <= maximumCompressedBytes) {
        return medium;
      }

      onProgress?.call(0.0);

      final low = await _compressOnce(
        source,
        quality: VideoQuality.LowQuality,
        frameRate: 24,
      );

      if (await low.length() > maximumCompressedBytes) {
        throw const LocalVideoCompressionException(
          'The compressed video still exceeds 50 MB. '
          'Please select a shorter clip.',
        );
      }

      return low;
    } finally {
      subscription?.unsubscribe();
      _compressing = false;
    }
  }

  Future<XFile> _compressOnce(
    XFile source, {
    required VideoQuality quality,
    required int frameRate,
  }) async {
    MediaInfo? result;

    try {
      result = await VideoCompress.compressVideo(
        source.path,
        quality: quality,
        deleteOrigin: false,
        includeAudio: true,
        frameRate: frameRate,
      );
    } on LocalVideoCompressionException {
      rethrow;
    } catch (_) {
      throw const LocalVideoCompressionException(
        'Unable to compress this video. Please try another MP4 file.',
      );
    }

    if (result == null) {
      throw const LocalVideoCompressionException(
        'The compressed video could not be prepared.',
      );
    }

    if (result.isCancel == true) {
      throw const LocalVideoCompressionException(
        'Video compression was cancelled.',
        cancelled: true,
      );
    }

    final path = result.path;

    if (path == null || path.isEmpty) {
      throw const LocalVideoCompressionException(
        'The compressed video could not be prepared.',
      );
    }

    final baseName = source.name.replaceFirst(RegExp(r'\.[^.]+$'), '');

    return XFile(
      path,
      name: '${baseName}_compressed.mp4',
      mimeType: 'video/mp4',
    );
  }
}
