import 'dart:typed_data';

class PreparedVideo {
  final String id;
  final String fileName;
  final String contentType;
  final Uint8List bytes;
  final int durationSeconds;
  final int width;
  final int height;
  final String checksum;
  final String caption;

  const PreparedVideo({
    required this.id,
    required this.fileName,
    required this.bytes,
    required this.durationSeconds,
    required this.width,
    required this.height,
    required this.checksum,
    this.contentType = 'video/mp4',
    this.caption = '',
  });

  int get fileSize => bytes.lengthInBytes;

  double get fileSizeMB => fileSize / (1024 * 1024);

  String get formattedFileSize => '${fileSizeMB.toStringAsFixed(2)} MB';

  double get aspectRatio => width > 0 && height > 0 ? width / height : 16 / 9;

  bool get isLandscape => width > height;

  bool get isPortrait => height > width;

  String get resolution => '$width × $height';

  String get formattedDuration {
    final minutes = durationSeconds ~/ 60;
    final seconds = durationSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  PreparedVideo copyWith({String? caption}) {
    return PreparedVideo(
      id: id,
      fileName: fileName,
      bytes: bytes,
      durationSeconds: durationSeconds,
      width: width,
      height: height,
      checksum: checksum,
      contentType: contentType,
      caption: caption ?? this.caption,
    );
  }
}
