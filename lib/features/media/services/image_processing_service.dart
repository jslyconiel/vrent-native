import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../models/prepared_media.dart';
import '../models/property_media.dart';

class MediaProcessingException implements Exception {
  final String message;

  const MediaProcessingException(this.message);

  @override
  String toString() => message;
}

class ImageProcessingService {
  static const int _mb = 1024 * 1024;

  static const int maximumInputBytes = 30 * _mb;

  static const int maximumImageBytes = 10 * _mb;

  static const int maximumPanoramaBytes = 20 * _mb;

  static const int maximumInputPixels = 40000000;

  static const Uuid _uuid = Uuid();

  const ImageProcessingService();

  Future<PreparedMedia> prepareImage({
    required Uint8List bytes,
    required String fileName,
    bool panorama = false,
  }) async {
    if (bytes.isEmpty) {
      throw const MediaProcessingException('The selected image is empty.');
    }

    if (bytes.lengthInBytes > maximumInputBytes) {
      throw const MediaProcessingException('The selected image exceeds 30 MB.');
    }

    final result = await compute(_processImage, <String, dynamic>{
      'bytes': bytes,
      'panorama': panorama,
    });

    final output = result['bytes'] as Uint8List;

    final safeName = _safeFileName(fileName);

    return PreparedMedia(
      id: _uuid.v4(),

      fileName: '$safeName.jpg',

      type: panorama ? PropertyMediaType.panorama : PropertyMediaType.image,

      contentType: 'image/jpeg',

      bytes: output,

      originalFileSize: bytes.lengthInBytes,

      width: result['width'] as int,

      height: result['height'] as int,

      checksum: sha256.convert(output).toString(),
    );
  }

  static String _safeFileName(String value) {
    final original = p.basenameWithoutExtension(value.replaceAll('\\', '/'));

    final cleaned = original
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');

    if (cleaned.isEmpty) {
      return 'vrent_photo';
    }

    return cleaned.length > 100 ? cleaned.substring(0, 100) : cleaned;
  }
}

// ==========================================
// IMAGE PROCESSING CALLBACK
// ==========================================

Map<String, dynamic> _processImage(Map<String, dynamic> input) {
  final bytes = input['bytes'] as Uint8List;

  final panorama = input['panorama'] as bool;

  final decoder = img.findDecoderForData(bytes);

  if (decoder == null) {
    throw const MediaProcessingException(
      'Unsupported or corrupted image format.',
    );
  }

  final info = decoder.startDecode(bytes);

  if (info == null) {
    throw const MediaProcessingException('Unable to read the selected image.');
  }

  if (info.width <= 0 ||
      info.height <= 0 ||
      info.width > 12000 ||
      info.height > 12000 ||
      info.width * info.height > ImageProcessingService.maximumInputPixels) {
    throw const MediaProcessingException(
      'Image resolution exceeds the supported limit.',
    );
  }

  if (info.numFrames > 1) {
    throw const MediaProcessingException('Animated images are not supported.');
  }

  final decoded = decoder.decodeFrame(0);

  if (decoded == null) {
    throw const MediaProcessingException(
      'The selected image cannot be decoded.',
    );
  }

  var image = img.bakeOrientation(decoded);

  if (image.width < 200 || image.height < 200) {
    throw const MediaProcessingException(
      'Image resolution must be at least 200 x 200.',
    );
  }

  // ========================================
  // PANORAMA PREPARATION
  // ========================================

  if (panorama) {
    // Equirectangular panoramas use a 2:1 ratio. Centre-crop other images
    // instead of rejecting them, then upscale when they are too small for
    // the minimum resolution enforced by the media API.
    image = _cropToPanoramaRatio(image);

    if (image.width < 2048) {
      image = img.copyResize(
        image,

        width: 2048,

        height: 1024,

        interpolation: img.Interpolation.cubic,
      );
    }
  }

  // ========================================
  // RESIZE IMAGE
  // ========================================

  final maximumWidth = panorama ? 8192 : 1920;

  final maximumHeight = panorama ? 4096 : 1920;

  final scale = math.min(
    maximumWidth / image.width,
    maximumHeight / image.height,
  );

  if (scale < 1) {
    image = img.copyResize(
      image,

      width: math.max(1, (image.width * scale).round()),

      height: math.max(1, (image.height * scale).round()),

      interpolation: img.Interpolation.average,
    );
  }

  // ========================================
  // REMOVE EMBEDDED METADATA
  // ========================================

  final cleanImage = img.Image(
    width: image.width,
    height: image.height,
    numChannels: 3,
  );

  img.fill(cleanImage, color: img.ColorRgb8(255, 255, 255));

  img.compositeImage(cleanImage, image);

  image = cleanImage;

  // ========================================
  // JPEG COMPRESSION
  // ========================================

  final maximumBytes = panorama
      ? ImageProcessingService.maximumPanoramaBytes
      : ImageProcessingService.maximumImageBytes;

  var quality = 85;

  var output = img.encodeJpg(image, quality: quality);

  while (output.lengthInBytes > maximumBytes && quality > 45) {
    quality -= 10;

    output = img.encodeJpg(image, quality: quality);
  }

  if (output.lengthInBytes > maximumBytes) {
    throw const MediaProcessingException(
      'Unable to compress the image within the upload limit.',
    );
  }

  return {'bytes': output, 'width': image.width, 'height': image.height};
}

// ==========================================
// PANORAMA CROPPING
// ==========================================

img.Image _cropToPanoramaRatio(img.Image image) {
  if (image.width == image.height * 2) {
    return image;
  }

  var width = image.width;

  var height = image.height;

  if (width > height * 2) {
    width = height * 2;
  } else {
    height = width ~/ 2;

    width = height * 2;
  }

  return img.copyCrop(
    image,

    x: (image.width - width) ~/ 2,

    y: (image.height - height) ~/ 2,

    width: width,

    height: height,
  );
}
