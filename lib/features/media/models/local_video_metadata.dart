class LocalVideoMetadata {
  final Duration duration;
  final int width;
  final int height;

  const LocalVideoMetadata({
    required this.duration,
    required this.width,
    required this.height,
  });

  int get durationSeconds => (duration.inMilliseconds / 1000).ceil();

  double get aspectRatio => width > 0 && height > 0 ? width / height : 16 / 9;

  bool get isLandscape => width > height;

  bool get isPortrait => height > width;

  String get resolution => '$width × $height';

  String get formattedDuration {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;

    return '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
