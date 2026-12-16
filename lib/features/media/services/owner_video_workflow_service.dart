import 'package:image_picker/image_picker.dart';

import '../models/prepared_video.dart';

import 'local_video_compression_service.dart';
import 'video_picker_service.dart';
import 'video_metadata_service.dart';
import 'video_preparation_service.dart';
import 'video_validation_service.dart';

enum VideoWorkflowStage { selecting, inspecting, compressing, finalizing }

extension VideoWorkflowStageLabel on VideoWorkflowStage {
  String get label {
    switch (this) {
      case VideoWorkflowStage.selecting:
        return 'Selecting video';

      case VideoWorkflowStage.inspecting:
        return 'Inspecting video';

      case VideoWorkflowStage.compressing:
        return 'Compressing video';

      case VideoWorkflowStage.finalizing:
        return 'Preparing video';
    }
  }
}

typedef VideoWorkflowProgressCallback = void Function(
  VideoWorkflowStage stage,
  double progress,
);

class OwnerVideoWorkflowService {
  final VideoPickerService _picker;
  final VideoMetadataService _metadata;
  final VideoPreparationService _preparation;
  final LocalVideoCompressionService _compression;

  bool _busy = false;

  OwnerVideoWorkflowService({
    VideoPickerService? picker,
    VideoMetadataService? metadata,
    VideoPreparationService? preparation,
    LocalVideoCompressionService? compression,
  }) : _picker = picker ?? VideoPickerService(),
       _metadata = metadata ?? VideoMetadataService(),
       _preparation = preparation ?? VideoPreparationService(),
       _compression = compression ?? LocalVideoCompressionService();

  bool get isBusy => _busy;

  Future<void> cancel() => _compression.cancel();

  Future<PreparedVideo?> selectFromGallery({
    String caption = '',
    VideoWorkflowProgressCallback? onProgress,
  }) {
    return _prepare(
      selectFile: _picker.pickFromGallery,
      caption: caption,
      onProgress: onProgress,
    );
  }

  Future<PreparedVideo?> recordFromCamera({
    String caption = '',
    VideoWorkflowProgressCallback? onProgress,
  }) {
    return _prepare(
      selectFile: _picker.recordFromCamera,
      caption: caption,
      onProgress: onProgress,
    );
  }

  Future<PreparedVideo?> _prepare({
    required Future<XFile?> Function() selectFile,
    required String caption,
    VideoWorkflowProgressCallback? onProgress,
  }) async {
    if (_busy) {
      throw const VideoValidationException(
        'Another video is already being prepared.',
      );
    }

    _busy = true;

    try {
      onProgress?.call(VideoWorkflowStage.selecting, 0);

      final file = await selectFile();

      if (file == null) {
        return null;
      }

      onProgress?.call(VideoWorkflowStage.inspecting, 0.1);

      // Validate the source before spending time compressing it.
      await _metadata.extract(file);

      onProgress?.call(VideoWorkflowStage.compressing, 0.15);

      XFile compressed;

      try {
        compressed = await _compression.compress(
          file,
          onProgress: (value) {
            onProgress?.call(
              VideoWorkflowStage.compressing,
              0.15 + (value * 0.7),
            );
          },
        );
      } on LocalVideoCompressionException catch (error) {
        if (error.cancelled) {
          throw VideoValidationException(error.message);
        }

        // Compression is optional when the source is already a valid MP4
        // within the upload limit. Keep it instead of rejecting the video.
        final sourceBytes = await file.length();

        if (sourceBytes > LocalVideoCompressionService.maximumCompressedBytes) {
          throw VideoValidationException(error.message);
        }

        compressed = file;
      }

      onProgress?.call(VideoWorkflowStage.finalizing, 0.9);

      final metadata = await _metadata.extract(compressed);

      final prepared = await _preparation.prepare(
        file: compressed,
        duration: metadata.duration,
        width: metadata.width,
        height: metadata.height,
        caption: caption,
      );

      onProgress?.call(VideoWorkflowStage.finalizing, 1);

      return prepared;
    } finally {
      _busy = false;
    }
  }
}
