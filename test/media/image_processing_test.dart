import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:vrent/features/media/models/property_media.dart';
import 'package:vrent/features/media/services/image_processing_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const service = ImageProcessingService();

  Uint8List createImage({int width = 800, int height = 600}) {
    final image = img.Image(width: width, height: height);

    img.fill(image, color: img.ColorRgb8(23, 107, 69));

    return img.encodePng(image);
  }

  test('Prepares a valid photograph', () async {
    final result = await service.prepareImage(
      bytes: createImage(),

      fileName: 'bedroom.png',
    );

    expect(result.type, PropertyMediaType.image);

    expect(result.contentType, 'image/jpeg');

    expect(result.width, 800);

    expect(result.height, 600);

    expect(result.fileName, 'bedroom.jpg');
  });

  test('Resizes large photographs', () async {
    final result = await service.prepareImage(
      bytes: createImage(width: 3000, height: 2000),

      fileName: 'large.png',
    );

    expect(result.width, 1920);

    expect(result.height, 1280);
  });

  test('Does not enlarge small photographs', () async {
    final result = await service.prepareImage(
      bytes: createImage(width: 400, height: 300),

      fileName: 'small.png',
    );

    expect(result.width, 400);

    expect(result.height, 300);
  });

  test('Rejects empty image', () async {
    await expectLater(
      service.prepareImage(bytes: Uint8List(0), fileName: 'empty.jpg'),

      throwsA(isA<MediaProcessingException>()),
    );
  });

  test('Rejects corrupted image', () async {
    await expectLater(
      service.prepareImage(
        bytes: Uint8List.fromList([1, 2, 3, 4, 5]),

        fileName: 'invalid.jpg',
      ),

      throwsA(isA<MediaProcessingException>()),
    );
  });

  test('Rejects tiny photograph', () async {
    await expectLater(
      service.prepareImage(
        bytes: createImage(width: 100, height: 100),

        fileName: 'tiny.png',
      ),

      throwsA(isA<MediaProcessingException>()),
    );
  });

  test('Accepts valid panorama', () async {
    final result = await service.prepareImage(
      bytes: createImage(width: 2048, height: 1024),

      fileName: 'tour.png',

      panorama: true,
    );

    expect(result.isPanorama, isTrue);

    expect(result.aspectRatio, 2);
  });

  test('Accepts panorama close to 2:1 aspect ratio', () async {
    final result = await service.prepareImage(
      bytes: createImage(width: 2048, height: 1080),

      fileName: 'wide-tour.png',

      panorama: true,
    );

    expect(result.isPanorama, isTrue);

    expect(result.width, 2048);

    expect(result.height, 1024);

    expect(result.aspectRatio, 2);
  });

  test('Crops panoramas to a 2:1 aspect ratio', () async {
    final result = await service.prepareImage(
      bytes: createImage(width: 2048, height: 1536),

      fileName: 'tall-tour.png',

      panorama: true,
    );

    expect(result.width, 2048);

    expect(result.height, 1024);

    expect(result.aspectRatio, 2);
  });

  test('Crops wide panoramas before upscaling', () async {
    final result = await service.prepareImage(
      bytes: createImage(width: 3000, height: 1000),

      fileName: 'wide-tour.png',

      panorama: true,
    );

    expect(result.width, 2048);

    expect(result.height, 1024);

    expect(result.aspectRatio, 2);
  });

  test('Upscales low resolution panoramas to the minimum size', () async {
    final result = await service.prepareImage(
      bytes: createImage(width: 1024, height: 512),

      fileName: 'small-tour.png',

      panorama: true,
    );

    expect(result.width, 2048);

    expect(result.height, 1024);

    expect(result.aspectRatio, 2);
  });

  test('Sanitizes photograph filename', () async {
    final result = await service.prepareImage(
      bytes: createImage(),

      fileName: '../My Room Photo!.png',
    );

    expect(result.fileName, 'My_Room_Photo_.jpg');
  });

  test('Generates SHA-256 checksum', () async {
    final result = await service.prepareImage(
      bytes: createImage(),

      fileName: 'checksum.png',
    );

    expect(result.checksum.length, 64);
  });

  test('Identical images have matching checksums', () async {
    final bytes = createImage();

    final first = await service.prepareImage(
      bytes: bytes,

      fileName: 'first.png',
    );

    final second = await service.prepareImage(
      bytes: bytes,

      fileName: 'second.png',
    );

    expect(first.checksum, second.checksum);

    expect(first.id, isNot(second.id));
  });

  test('Builds upload request payload', () async {
    final result = await service.prepareImage(
      bytes: createImage(),

      fileName: 'room.png',
    );

    final request = result.toUploadRequest(propertyId: 'property-001');

    expect(request['propertyId'], 'property-001');

    expect(request['mediaType'], 'image');

    expect(request['contentType'], 'image/jpeg');

    expect(request['fileSize'], result.fileSize);
  });

  test('Updates media caption', () async {
    final result = await service.prepareImage(
      bytes: createImage(),

      fileName: 'room.png',
    );

    final updated = result.copyWith(caption: 'Private bedroom with window');

    expect(updated.caption, 'Private bedroom with window');

    expect(updated.id, result.id);

    expect(updated.checksum, result.checksum);
  });
}
