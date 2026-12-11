import 'dart:typed_data';

import 'property_media.dart';

class PreparedMedia {
  final String id;

  final String fileName;

  final PropertyMediaType type;

  final String contentType;

  final Uint8List bytes;

  final int originalFileSize;

  final int width;

  final int height;

  final String checksum;

  final String caption;

  const PreparedMedia({
    required this.id,
    required this.fileName,
    required this.type,
    required this.contentType,
    required this.bytes,
    required this.originalFileSize,
    required this.width,
    required this.height,
    required this.checksum,
    this.caption = '',
  });

  int get fileSize => bytes.lengthInBytes;

  bool get isImage => type == PropertyMediaType.image;

  bool get isVideo => type == PropertyMediaType.video;

  bool get isPanorama => type == PropertyMediaType.panorama;

  bool get hasDimensions => width > 0 && height > 0;

  double get aspectRatio => hasDimensions ? width / height : 16 / 9;

  double get fileSizeMB => fileSize / (1024 * 1024);

  int get savedBytes =>
      originalFileSize > fileSize ? originalFileSize - fileSize : 0;

  double get compressionPercentage {
    if (originalFileSize <= 0) {
      return 0;
    }

    return savedBytes / originalFileSize * 100;
  }

  String get formattedFileSize => formatBytes(fileSize);

  String get formattedOriginalSize => formatBytes(originalFileSize);

  String get formattedSavedSize => formatBytes(savedBytes);

  static String formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  PreparedMedia copyWith({String? caption}) {
    return PreparedMedia(
      id: id,
      fileName: fileName,
      type: type,
      contentType: contentType,
      bytes: bytes,
      originalFileSize: originalFileSize,
      width: width,
      height: height,
      checksum: checksum,
      caption: caption ?? this.caption,
    );
  }

  Map<String, dynamic> toUploadRequest({required String propertyId}) {
    return {
      'propertyId': propertyId,
      'mediaType': type.name,
      'contentType': contentType,
      'fileSize': fileSize,
      'fileName': fileName,
      'caption': caption,
    };
  }
}
