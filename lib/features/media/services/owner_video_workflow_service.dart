import 'package:image_picker/image_picker.dart';

import '../models/prepared_video.dart';

import 'video_picker_service.dart';
import 'video_metadata_service.dart';
import 'video_preparation_service.dart';
import 'video_validation_service.dart';

class OwnerVideoWorkflowService {
  final VideoPickerService _picker;
  final VideoMetadataService _metadata;
  final VideoPreparationService _preparation;

  bool _busy = false;

  OwnerVideoWorkflowService({
    VideoPickerService? picker,
    VideoMetadataService? metadata,
    VideoPreparationService? preparation,
  }) : _picker = picker ?? VideoPickerService(),
       _metadata = metadata ?? VideoMetadataService(),
       _preparation = preparation ?? VideoPreparationService();

  bool get isBusy => _busy;

  Future<PreparedVideo?> selectFromGallery({String caption = ''}) {
    return _prepare(selectFile: _picker.pickFromGallery, caption: caption);
  }

  Future<PreparedVideo?> recordFromCamera({String caption = ''}) {
    return _prepare(selectFile: _picker.recordFromCamera, caption: caption);
  }

  Future<PreparedVideo?> _prepare({
    required Future<XFile?> Function() selectFile,
    required String caption,
  }) async {
    if (_busy) {
      throw const VideoValidationException(
        'Another video is already being prepared.',
      );
    }

    _busy = true;

    try {
      final file = await selectFile();

      if (file == null) {
        return null;
      }

      final metadata = await _metadata.extract(file);

      return await _preparation.prepare(
        file: file,

        duration: metadata.duration,

        width: metadata.width,
        height: metadata.height,

        caption: caption,
      );
    } finally {
      _busy = false;
    }
  }
}
