class MediaViewingUrl {
  final String propertyId;
  final String mediaId;
  final Uri url;
  final String contentType;
  final int expiresIn;
  final DateTime expiresAt;

  const MediaViewingUrl({
    required this.propertyId,
    required this.mediaId,
    required this.url,
    required this.contentType,
    required this.expiresIn,
    required this.expiresAt,
  });

  bool get isExpired => !DateTime.now().isBefore(expiresAt);

  bool get needsRefresh => remainingTime.inSeconds <= 30;

  Duration get remainingTime {
    final remaining = expiresAt.difference(DateTime.now());

    return remaining.isNegative ? Duration.zero : remaining;
  }

  bool get isImage => contentType.startsWith('image/');

  bool get isVideo => contentType.startsWith('video/');

  factory MediaViewingUrl.fromMap(Map<String, dynamic> map) {
    final url = Uri.parse(map['url'] as String);

    final host = url.host.toLowerCase();

    if (url.scheme != 'https' ||
        !host.endsWith('.backblazeb2.com') ||
        url.userInfo.isNotEmpty ||
        url.hasFragment ||
        (url.hasPort && url.port != 443)) {
      throw const FormatException('Invalid media viewing URL.');
    }

    final expiresIn = map['expiresIn'] as int;

    if (expiresIn <= 0 || expiresIn > 300) {
      throw const FormatException('Invalid media URL expiration.');
    }

    final serverExpiration = DateTime.parse(map['expiresAt'] as String);

    final localExpiration = DateTime.now().add(Duration(seconds: expiresIn));

    final expiresAt = serverExpiration.isBefore(localExpiration)
        ? serverExpiration
        : localExpiration;

    return MediaViewingUrl(
      propertyId: map['propertyId'] as String,
      mediaId: map['mediaId'] as String,
      url: url,
      contentType: map['contentType'] as String,
      expiresIn: expiresIn,
      expiresAt: expiresAt,
    );
  }

  @override
  String toString() {
    return 'MediaViewingUrl('
        'propertyId: $propertyId, '
        'mediaId: $mediaId, '
        'expiresAt: $expiresAt)';
  }
}
