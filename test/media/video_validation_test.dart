import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/services/video_validation_service.dart';

void main() {
  const validator = VideoValidationService();

  group('Video file validation', () {
    test('accepts valid MP4 filename', () {
      expect(
        () =>
            validator.validateFile(fileName: 'walkthrough.mp4', fileSize: 1024),
        returnsNormally,
      );
    });

    test('accepts uppercase MP4 extension', () {
      expect(
        () =>
            validator.validateFile(fileName: 'walkthrough.MP4', fileSize: 1024),
        returnsNormally,
      );
    });

    test('rejects unsupported file extension', () {
      expect(
        () =>
            validator.validateFile(fileName: 'walkthrough.avi', fileSize: 1024),
        throwsA(isA<VideoValidationException>()),
      );
    });

    test('rejects empty filename', () {
      expect(
        () => validator.validateFile(fileName: '', fileSize: 1024),
        throwsA(isA<VideoValidationException>()),
      );
    });

    test('rejects empty video file', () {
      expect(
        () => validator.validateFile(fileName: 'walkthrough.mp4', fileSize: 0),
        throwsA(isA<VideoValidationException>()),
      );
    });

    test('accepts maximum allowed file size', () {
      expect(
        () => validator.validateFile(
          fileName: 'walkthrough.mp4',
          fileSize: 100 * 1024 * 1024,
        ),
        returnsNormally,
      );
    });

    test('rejects oversized video', () {
      expect(
        () => validator.validateFile(
          fileName: 'walkthrough.mp4',
          fileSize: (100 * 1024 * 1024) + 1,
        ),
        throwsA(isA<VideoValidationException>()),
      );
    });
  });

  group('Video signature validation', () {
    test('accepts expected MP4 signature', () {
      final bytes = Uint8List(32);

      bytes.setRange(4, 8, 'ftyp'.codeUnits);

      expect(() => validator.validateFileSignature(bytes), returnsNormally);
    });

    test('rejects invalid MP4 signature', () {
      expect(
        () => validator.validateFileSignature(Uint8List(32)),
        throwsA(isA<VideoValidationException>()),
      );
    });

    test('rejects truncated video header', () {
      expect(
        () => validator.validateFileSignature(Uint8List(8)),
        throwsA(isA<VideoValidationException>()),
      );
    });
  });

  group('Video metadata validation', () {
    test('accepts standard landscape video', () {
      expect(
        () => validator.validateMetadata(
          duration: const Duration(minutes: 2),
          width: 1920,
          height: 1080,
        ),
        returnsNormally,
      );
    });

    test('accepts portrait video', () {
      expect(
        () => validator.validateMetadata(
          duration: const Duration(seconds: 30),
          width: 1080,
          height: 1920,
        ),
        returnsNormally,
      );
    });

    test('accepts five minute video', () {
      expect(
        () => validator.validateMetadata(
          duration: const Duration(minutes: 5),
          width: 1920,
          height: 1080,
        ),
        returnsNormally,
      );
    });

    test('rejects video longer than five minutes', () {
      expect(
        () => validator.validateMetadata(
          duration: const Duration(seconds: 301),
          width: 1920,
          height: 1080,
        ),
        throwsA(isA<VideoValidationException>()),
      );
    });

    test('rejects video shorter than one second', () {
      expect(
        () => validator.validateMetadata(
          duration: const Duration(milliseconds: 500),
          width: 1920,
          height: 1080,
        ),
        throwsA(isA<VideoValidationException>()),
      );
    });

    test('rejects insufficient resolution', () {
      expect(
        () => validator.validateMetadata(
          duration: const Duration(seconds: 30),
          width: 100,
          height: 100,
        ),
        throwsA(isA<VideoValidationException>()),
      );
    });

    test('rejects excessive resolution', () {
      expect(
        () => validator.validateMetadata(
          duration: const Duration(seconds: 30),
          width: 8192,
          height: 4320,
        ),
        throwsA(isA<VideoValidationException>()),
      );
    });
  });

  group('Video caption validation', () {
    test('trims caption whitespace', () {
      expect(validator.validateCaption('  Room tour  '), 'Room tour');
    });

    test('accepts empty caption', () {
      expect(validator.validateCaption(''), '');
    });

    test('accepts 500 character caption', () {
      final caption = List.filled(500, 'a').join();

      expect(validator.validateCaption(caption).length, 500);
    });

    test('rejects oversized caption', () {
      final caption = List.filled(501, 'a').join();

      expect(
        () => validator.validateCaption(caption),
        throwsA(isA<VideoValidationException>()),
      );
    });
  });
}
