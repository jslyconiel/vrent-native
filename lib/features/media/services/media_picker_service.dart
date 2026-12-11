import 'package:image_picker/image_picker.dart';

import '../models/prepared_media.dart';
import 'image_processing_service.dart';

class MediaPickerFailure {
  final String fileName;

  final String message;

  const MediaPickerFailure({required this.fileName, required this.message});
}

class MediaPickerResult {
  final List<PreparedMedia> items;

  final List<MediaPickerFailure> failures;

  const MediaPickerResult({this.items = const [], this.failures = const []});

  bool get isEmpty => items.isEmpty && failures.isEmpty;

  bool get hasFailures => failures.isNotEmpty;

  bool get hasItems => items.isNotEmpty;

  int get totalBytes => items.fold(0, (total, item) => total + item.fileSize);
}

class MediaPickerService {
  final ImagePicker _picker;

  final ImageProcessingService _processor;

  MediaPickerService({ImagePicker? picker, ImageProcessingService? processor})
    : _picker = picker ?? ImagePicker(),
      _processor = processor ?? const ImageProcessingService();

  // ========================================
  // PICK MULTIPLE PHOTOGRAPHS
  // ========================================

  Future<MediaPickerResult> pickPhotographs({int maximumItems = 15}) async {
    if (maximumItems <= 0) {
      throw const MediaProcessingException(
        'No photograph slots are available.',
      );
    }

    final files = await _picker.pickMultiImage();

    return _prepareFiles(files, maximumItems: maximumItems, panorama: false);
  }

  // ========================================
  // CAPTURE PHOTOGRAPH
  // ========================================

  Future<MediaPickerResult> capturePhotograph() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,

      preferredCameraDevice: CameraDevice.rear,
    );

    if (file == null) {
      return const MediaPickerResult();
    }

    return _prepareFiles([file], maximumItems: 1, panorama: false);
  }

  // ========================================
  // PICK 360-DEGREE PANORAMAS
  // ========================================

  Future<MediaPickerResult> pickPanoramas({int maximumItems = 8}) async {
    if (maximumItems <= 0) {
      throw const MediaProcessingException('No panorama slots are available.');
    }

    final files = await _picker.pickMultiImage();

    return _prepareFiles(files, maximumItems: maximumItems, panorama: true);
  }

  // ========================================
  // RECOVER INTERRUPTED ANDROID PICKER
  // ========================================

  Future<MediaPickerResult> recoverLostPhotographs({
    int maximumItems = 15,
  }) async {
    final response = await _picker.retrieveLostData();

    if (response.isEmpty) {
      return const MediaPickerResult();
    }

    final files = response.files;

    if (files == null) {
      return MediaPickerResult(
        failures: [
          MediaPickerFailure(
            fileName: 'Recovered photograph',

            message:
                response.exception?.message ??
                'Unable to recover selected media.',
          ),
        ],
      );
    }

    return _prepareFiles(files, maximumItems: maximumItems, panorama: false);
  }

  // ========================================
  // PREPARE SELECTED FILES
  // ========================================

  Future<MediaPickerResult> _prepareFiles(
    List<XFile> files, {
    required int maximumItems,
    required bool panorama,
  }) async {
    final items = <PreparedMedia>[];

    final failures = <MediaPickerFailure>[];

    final checksums = <String>{};

    if (maximumItems <= 0) {
      return const MediaPickerResult();
    }

    // Limit each preparation batch to five files.
    final batchLimit = maximumItems > 5 ? 5 : maximumItems;

    for (final file in files) {
      if (items.length >= batchLimit) {
        failures.add(
          MediaPickerFailure(
            fileName: file.name,

            message: 'Maximum selection batch reached. Add this file in another batch.',
          ),
        );

        continue;
      }

      try {
        final length = await file.length();

        if (length > ImageProcessingService.maximumInputBytes) {
          throw const MediaProcessingException(
            'The selected image exceeds 30 MB.',
          );
        }

        final bytes = await file.readAsBytes();

        final prepared = await _processor.prepareImage(
          bytes: bytes,

          fileName: file.name,

          panorama: panorama,
        );

        if (!checksums.add(prepared.checksum)) {
          failures.add(
            MediaPickerFailure(
              fileName: file.name,

              message: 'Duplicate photograph skipped.',
            ),
          );

          continue;
        }

        items.add(prepared);
      } catch (error) {
        failures.add(
          MediaPickerFailure(fileName: file.name, message: error.toString()),
        );
      }
    }

    return MediaPickerResult(
      items: List.unmodifiable(items),

      failures: List.unmodifiable(failures),
    );
  }
}
