import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/features/media/models/property_media.dart';

void main() {
  Map<String, dynamic> validMedia() {
    return {
      'propertyId': 'property-001',
      'ownerId': 'owner-001',
      'type': 'image',
      'status': 'ready',
      'objectKey': 'properties/owner-001/property-001/image/photo.jpg',
      'fileName': 'photo.jpg',
      'contentType': 'image/jpeg',
      'fileSize': 1048576,
      'width': 1920,
      'height': 1080,
      'durationSeconds': 0,
      'isCover': true,
      'sortOrder': 0,
    };
  }

  group('PropertyMedia', () {
    test('Parses valid image metadata', () {
      final media = PropertyMedia.fromMap('media-001', validMedia());

      expect(media.id, 'media-001');
      expect(media.isImage, isTrue);
      expect(media.isReady, isTrue);
      expect(media.isCover, isTrue);
    });

    test('Ready images can become cover photos', () {
      final media = PropertyMedia.fromMap('media-001', validMedia());

      expect(media.canSetAsCover, isTrue);
    });

    test('Pending images cannot become cover photos', () {
      final data = validMedia();

      data['status'] = 'pending';

      final media = PropertyMedia.fromMap('media-001', data);

      expect(media.canSetAsCover, isFalse);
      expect(media.canDisplay, isFalse);
    });

    test('Video cannot become cover photo', () {
      final data = validMedia();

      data['type'] = 'video';
      data['contentType'] = 'video/mp4';

      final media = PropertyMedia.fromMap('media-001', data);

      expect(media.isVideo, isTrue);
      expect(media.canSetAsCover, isFalse);
    });

    test('Panorama metadata is recognized', () {
      final data = validMedia();

      data['type'] = 'panorama';

      final media = PropertyMedia.fromMap('media-001', data);

      expect(media.isPanorama, isTrue);
    });

    test('Calculates aspect ratio correctly', () {
      final media = PropertyMedia.fromMap('media-001', validMedia());

      expect(media.aspectRatio, closeTo(16 / 9, 0.001));
    });

    test('Formats file size correctly', () {
      final media = PropertyMedia.fromMap('media-001', validMedia());

      expect(media.formattedFileSize, '1.0 MB');
    });

    test('Formats video duration correctly', () {
      final data = validMedia();

      data['type'] = 'video';
      data['durationSeconds'] = 125;

      final media = PropertyMedia.fromMap('media-001', data);

      expect(media.formattedDuration, '02:05');
    });

    test('Rejects invalid media type', () {
      final data = validMedia();

      data['type'] = 'unsupported';

      expect(
        () => PropertyMedia.fromMap('media-001', data),
        throwsFormatException,
      );
    });

    test('Rejects invalid media status', () {
      final data = validMedia();

      data['status'] = 'unknown';

      expect(
        () => PropertyMedia.fromMap('media-001', data),
        throwsFormatException,
      );
    });

    test('Rejects invalid file size', () {
      final data = validMedia();

      data['fileSize'] = -1;

      expect(
        () => PropertyMedia.fromMap('media-001', data),
        throwsFormatException,
      );
    });

    test('Rejects missing owner identity', () {
      final data = validMedia();

      data.remove('ownerId');

      expect(
        () => PropertyMedia.fromMap('media-001', data),
        throwsFormatException,
      );
    });

    test('Detects expired upload sessions', () {
      final data = validMedia();

      data['status'] = 'pending';

      data['expiresAt'] = DateTime.now().subtract(const Duration(minutes: 20));

      final media = PropertyMedia.fromMap('media-001', data);

      expect(media.isExpired, isTrue);
    });

    test('Deleted media cannot be displayed', () {
      final data = validMedia();

      data['status'] = 'deleted';

      final media = PropertyMedia.fromMap('media-001', data);

      expect(media.isDeleted, isTrue);
      expect(media.canDisplay, isFalse);
    });

    test('Serializes and restores media metadata', () {
      final original = PropertyMedia.fromMap('media-001', validMedia());

      final restored = PropertyMedia.fromMap(original.id, original.toMap());

      expect(restored.id, original.id);

      expect(restored.objectKey, original.objectKey);

      expect(restored.type, original.type);

      expect(restored.status, original.status);

      expect(restored.fileSize, original.fileSize);

      expect(restored.isCover, original.isCover);
    });
  });
}
