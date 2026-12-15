import 'package:crypto/crypto.dart';
import 'package:image_picker/image_picker.dart';

import '../models/prepared_video.dart';
import 'video_validation_service.dart';

class VideoPreparationService {
  final VideoValidationService _validator;

  VideoPreparationService({VideoValidationService? validator})
    : _validator = validator ?? const VideoValidationService();

  Future<PreparedVideo> prepare({
    required XFile file,
    required Duration duration,
    required int width,
    required int height,
    String caption = '',
  }) async {
    final fileSize = await file.length();

    _validator.validateFile(fileName: file.name, fileSize: fileSize);

    _validator.validateMetadata(
      duration: duration,
      width: width,
      height: height,
    );

    final normalizedCaption = _validator.validateCaption(caption);

    final bytes = await file.readAsBytes();

    _validator.validateFile(fileName: file.name, fileSize: bytes.lengthInBytes);

    if (bytes.lengthInBytes != fileSize) {
      throw const VideoValidationException(
        'The selected video changed during preparation.',
      );
    }

    _validator.validateFileSignature(bytes);

    final checksum = sha256.convert(bytes).toString();

    return PreparedVideo(
      id: checksum,
      fileName: file.name,
      bytes: bytes,
      durationSeconds: (duration.inMilliseconds / 1000).ceil(),
      width: width,
      height: height,
      checksum: checksum,
      caption: normalizedCaption,
      localPath: file.path,
    );
  }
}
