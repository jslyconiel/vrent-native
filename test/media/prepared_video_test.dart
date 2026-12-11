import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/prepared_video.dart';

void main() {
  PreparedVideo createVideo({
    int width = 1920,
    int height = 1080,
    int durationSeconds = 155,
    String caption = '',
  }) {
    return PreparedVideo(
      id: 'test-video',
      fileName: 'walkthrough.mp4',
      bytes: Uint8List(1024 * 1024),
      durationSeconds: durationSeconds,
      width: width,
      height: height,
      checksum: List.filled(64, 'a').join(),
      caption: caption,
    );
  }

  group('PreparedVideo', () {
    test('uses MP4 content type', () {
      expect(createVideo().contentType, 'video/mp4');
    });

    test('calculates file size', () {
      expect(createVideo().fileSize, 1024 * 1024);
    });

    test('calculates file size in megabytes', () {
      expect(createVideo().fileSizeMB, 1.0);
    });

    test('formats file size', () {
      expect(createVideo().formattedFileSize, '1.00 MB');
    });

    test('formats duration', () {
      expect(createVideo().formattedDuration, '02:35');
    });

    test('formats resolution', () {
      expect(createVideo().resolution, '1920 × 1080');
    });

    test('identifies landscape orientation', () {
      final video = createVideo();

      expect(video.isLandscape, true);
      expect(video.isPortrait, false);
    });

    test('identifies portrait orientation', () {
      final video = createVideo(width: 1080, height: 1920);

      expect(video.isPortrait, true);
      expect(video.isLandscape, false);
    });

    test('calculates aspect ratio', () {
      expect(createVideo().aspectRatio, closeTo(16 / 9, 0.001));
    });

    test('updates caption without changing original', () {
      final original = createVideo();

      final updated = original.copyWith(caption: 'Private bedroom walkthrough');

      expect(original.caption, '');

      expect(updated.caption, 'Private bedroom walkthrough');
    });

    test('preserves checksum when editing caption', () {
      final original = createVideo();

      final updated = original.copyWith(caption: 'Updated caption');

      expect(updated.checksum, original.checksum);
    });

    test('preserves video data when editing caption', () {
      final original = createVideo();

      final updated = original.copyWith(caption: 'Updated caption');

      expect(updated.id, original.id);
      expect(updated.bytes, same(original.bytes));
      expect(updated.fileSize, original.fileSize);
      expect(updated.width, original.width);
      expect(updated.height, original.height);

      expect(updated.durationSeconds, original.durationSeconds);
    });
  });
}
