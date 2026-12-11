import 'package:image_picker/image_picker.dart';

import 'video_validation_service.dart';

class VideoPickerService {
  final ImagePicker _picker;
  final VideoValidationService _validator;

  VideoPickerService({ImagePicker? picker, VideoValidationService? validator})
    : _picker = picker ?? ImagePicker(),
      _validator = validator ?? const VideoValidationService();

  Future<XFile?> pickFromGallery() async {
    return _pickVideo(ImageSource.gallery);
  }

  Future<XFile?> recordFromCamera() async {
    return _pickVideo(ImageSource.camera);
  }

  Future<XFile?> _pickVideo(ImageSource source) async {
    final file = await _picker.pickVideo(
      source: source,

      maxDuration: const Duration(
        seconds: VideoValidationService.maximumDurationSeconds,
      ),
    );

    if (file == null) {
      return null;
    }

    final fileSize = await file.length();

    _validator.validateFile(fileName: file.name, fileSize: fileSize);

    return file;
  }
}
