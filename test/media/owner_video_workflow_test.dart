import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import 'package:vrent/features/media/models/local_video_metadata.dart';
import 'package:vrent/features/media/models/prepared_video.dart';
import 'package:vrent/features/media/services/local_video_compression_service.dart';
import 'package:vrent/features/media/services/owner_video_workflow_service.dart';
import 'package:vrent/features/media/services/video_metadata_service.dart';
import 'package:vrent/features/media/services/video_picker_service.dart';
import 'package:vrent/features/media/services/video_preparation_service.dart';
import 'package:vrent/features/media/services/video_validation_service.dart';

class _FakePicker extends VideoPickerService {
  _FakePicker(this.file);

  final XFile file;

  @override
  Future<XFile?> pickFromGallery() async => file;
}

class _FakeMetadata extends VideoMetadataService {
  @override
  Future<LocalVideoMetadata> extract(XFile file) async {
    return const LocalVideoMetadata(
      duration: Duration(seconds: 10),
      width: 1920,
      height: 1080,
    );
  }
}

class _FailingCompression extends LocalVideoCompressionService {
  _FailingCompression({this.cancelled = false});

  final bool cancelled;

  @override
  Future<XFile> compress(
    XFile source, {
    void Function(double progress)? onProgress,
  }) async {
    throw LocalVideoCompressionException(
      'Unable to compress this video. Please try another MP4 file.',
      cancelled: cancelled,
    );
  }
}

class _RecordingPreparation extends VideoPreparationService {
  XFile? received;

  @override
  Future<PreparedVideo> prepare({
    required XFile file,
    required Duration duration,
    required int width,
    required int height,
    String caption = '',
  }) async {
    received = file;

    return PreparedVideo(
      id: 'id',
      fileName: file.name,
      bytes: Uint8List(0),
      durationSeconds: duration.inSeconds,
      width: width,
      height: height,
      checksum: 'checksum',
      caption: caption,
      localPath: file.path,
    );
  }
}

XFile _sourceVideo() {
  return XFile.fromData(
    Uint8List.fromList([0, 0, 0, 32, 102, 116, 121, 112]),
    name: 'tour.mp4',
    mimeType: 'video/mp4',
    length: 8,
    path: 'tour.mp4',
  );
}

void main() {
  test('Falls back to the source video when compression fails', () async {
    final source = _sourceVideo();

    final preparation = _RecordingPreparation();

    final workflow = OwnerVideoWorkflowService(
      picker: _FakePicker(source),
      metadata: _FakeMetadata(),
      preparation: preparation,
      compression: _FailingCompression(),
    );

    final result = await workflow.selectFromGallery();

    expect(result, isNotNull);
    expect(preparation.received?.name, 'tour.mp4');
  });

  test('Does not fall back when compression is cancelled', () async {
    final source = _sourceVideo();

    final workflow = OwnerVideoWorkflowService(
      picker: _FakePicker(source),
      metadata: _FakeMetadata(),
      preparation: _RecordingPreparation(),
      compression: _FailingCompression(cancelled: true),
    );

    await expectLater(
      workflow.selectFromGallery(),

      throwsA(isA<VideoValidationException>()),
    );
  });
}
