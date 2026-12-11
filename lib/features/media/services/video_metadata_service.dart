import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import '../models/local_video_metadata.dart';

import 'local_video_controller.dart';
import 'video_validation_service.dart';

class VideoMetadataService {
  final VideoValidationService _validator;

  VideoMetadataService({VideoValidationService? validator})
    : _validator = validator ?? const VideoValidationService();

  Future<LocalVideoMetadata> extract(XFile file) async {
    final fileSize = await file.length();

    _validator.validateFile(fileName: file.name, fileSize: fileSize);

    VideoPlayerController? controller;

    try {
      controller = createLocalVideoController(file);

      await controller.initialize().timeout(const Duration(seconds: 30));

      final value = controller.value;

      if (!value.isInitialized || value.hasError) {
        throw const VideoValidationException(
          'Unable to read video information.',
        );
      }

      final duration = value.duration;

      final width = value.size.width.round();
      final height = value.size.height.round();

      _validator.validateMetadata(
        duration: duration,
        width: width,
        height: height,
      );

      return LocalVideoMetadata(
        duration: duration,
        width: width,
        height: height,
      );
    } on VideoValidationException {
      rethrow;
    } catch (_) {
      throw const VideoValidationException(
        'Unable to inspect the selected video. '
        'Please select a supported MP4 file.',
      );
    } finally {
      await controller?.dispose();
    }
  }
}
