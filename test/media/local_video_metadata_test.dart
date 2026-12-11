import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/local_video_metadata.dart';

void main() {
  group('LocalVideoMetadata', () {
    const metadata = LocalVideoMetadata(
      duration: Duration(minutes: 2, seconds: 35),
      width: 1920,
      height: 1080,
    );

    test('returns correct duration in seconds', () {
      expect(metadata.durationSeconds, 155);
    });

    test('formats video duration', () {
      expect(metadata.formattedDuration, '02:35');
    });

    test('formats video resolution', () {
      expect(metadata.resolution, '1920 × 1080');
    });

    test('identifies landscape video', () {
      expect(metadata.isLandscape, true);
      expect(metadata.isPortrait, false);
    });

    test('calculates aspect ratio', () {
      expect(metadata.aspectRatio, closeTo(16 / 9, 0.001));
    });

    test('identifies portrait video', () {
      const portrait = LocalVideoMetadata(
        duration: Duration(seconds: 30),
        width: 1080,
        height: 1920,
      );

      expect(portrait.isPortrait, true);
      expect(portrait.isLandscape, false);
    });

    test('handles square video', () {
      const square = LocalVideoMetadata(
        duration: Duration(seconds: 30),
        width: 1080,
        height: 1080,
      );

      expect(square.isLandscape, false);
      expect(square.isPortrait, false);
      expect(square.aspectRatio, 1);
    });

    test('handles invalid dimensions safely', () {
      const invalid = LocalVideoMetadata(
        duration: Duration.zero,
        width: 0,
        height: 0,
      );

      expect(invalid.aspectRatio, closeTo(16 / 9, 0.001));
    });

    test('rounds fractional seconds upward', () {
      const fractional = LocalVideoMetadata(
        duration: Duration(milliseconds: 1500),
        width: 1920,
        height: 1080,
      );

      expect(fractional.durationSeconds, 2);
    });

    test('formats maximum allowed duration', () {
      const maximum = LocalVideoMetadata(
        duration: Duration(minutes: 5),
        width: 1920,
        height: 1080,
      );

      expect(maximum.formattedDuration, '05:00');
    });
  });
}
