class MediaApiConfig {
  final bool uploadEnabled;

  final String? uploadDisabledReason;

  final bool videoEnabled;

  final String? videoDisabledReason;

  final Map<String, dynamic> limits;

  final int maximumPropertyBytes;

  final int maximumPendingUploads;

  final int uploadSessionSeconds;

  final int uploadUrlSeconds;

  const MediaApiConfig({
    required this.uploadEnabled,
    this.uploadDisabledReason,
    this.videoEnabled = false,
    this.videoDisabledReason,
    required this.limits,
    required this.maximumPropertyBytes,
    required this.maximumPendingUploads,
    required this.uploadSessionSeconds,
    required this.uploadUrlSeconds,
  });

  factory MediaApiConfig.fromMap(Map<String, dynamic> map) {
    final freeTierGuard = map['freeTierGuard'];
    final reasons = freeTierGuard is Map ? freeTierGuard['reasons'] : null;
    final firstReason = reasons is List
        ? reasons
              .whereType<String>()
              .map((reason) => reason.trim())
              .firstWhere((reason) => reason.isNotEmpty, orElse: () => '')
        : '';
    final uploadEnabled = map['uploadEnabled'] == true;

    return MediaApiConfig(
      uploadEnabled: uploadEnabled,
      videoEnabled: map['videoEnabled'] == true,
      videoDisabledReason: map['videoDisabledReason'] is String
          ? map['videoDisabledReason'] as String
          : map.containsKey('videoEnabled')
              ? null
              : 'Update the media server to check video availability.',

      uploadDisabledReason: uploadEnabled
          ? null
          : firstReason.isNotEmpty
          ? firstReason
          : 'Cloud storage is disabled by server configuration.',

      limits: Map<String, dynamic>.from(map['limits'] as Map),

      maximumPropertyBytes: map['maximumPropertyBytes'] as int,

      maximumPendingUploads: map['maximumPendingUploads'] as int,

      uploadSessionSeconds: map['uploadSessionSeconds'] as int,

      uploadUrlSeconds: map['uploadUrlSeconds'] as int,
    );
  }
}

// ==========================================
// MEDIA ITEM QUOTA
// ==========================================

class MediaItemQuota {
  final int used;

  final int maximum;

  final int remaining;

  const MediaItemQuota({
    required this.used,
    required this.maximum,
    required this.remaining,
  });

  bool get isFull => remaining <= 0;

  double get usagePercentage {
    if (maximum <= 0) {
      return 0;
    }

    return (used / maximum).clamp(0.0, 1.0).toDouble();
  }

  factory MediaItemQuota.fromMap(Map<String, dynamic> map) {
    return MediaItemQuota(
      used: map['used'] as int,

      maximum: map['maximum'] as int,

      remaining: map['remaining'] as int,
    );
  }
}

// ==========================================
// PROPERTY STORAGE QUOTA
// ==========================================

class PropertyMediaQuota {
  final MediaItemQuota images;

  final MediaItemQuota videos;

  final MediaItemQuota panoramas;

  final int usedBytes;

  final int maximumBytes;

  final int remainingBytes;

  final int pendingUploads;

  const PropertyMediaQuota({
    required this.images,
    required this.videos,
    required this.panoramas,
    required this.usedBytes,
    required this.maximumBytes,
    required this.remainingBytes,
    required this.pendingUploads,
  });

  double get storageUsage {
    if (maximumBytes <= 0) {
      return 0;
    }

    return (usedBytes / maximumBytes).clamp(0.0, 1.0).toDouble();
  }

  bool get isStorageFull => remainingBytes <= 0;

  factory PropertyMediaQuota.fromMap(Map<String, dynamic> map) {
    final storage = Map<String, dynamic>.from(map['storage'] as Map);

    return PropertyMediaQuota(
      images: MediaItemQuota.fromMap(
        Map<String, dynamic>.from(map['images'] as Map),
      ),

      videos: MediaItemQuota.fromMap(
        Map<String, dynamic>.from(map['videos'] as Map),
      ),

      panoramas: MediaItemQuota.fromMap(
        Map<String, dynamic>.from(map['panoramas'] as Map),
      ),

      usedBytes: storage['usedBytes'] as int,

      maximumBytes: storage['maximumBytes'] as int,

      remainingBytes: storage['remainingBytes'] as int,

      pendingUploads: map['pendingUploads'] as int,
    );
  }
}

// ==========================================
// UPLOAD SESSION
// ==========================================

class MediaUploadSession {
  final String sessionId;

  final String mediaId;

  final String propertyId;

  final String mediaType;

  final String objectKey;

  final String contentType;

  final int fileSize;

  final DateTime expiresAt;

  const MediaUploadSession({
    required this.sessionId,
    required this.mediaId,
    required this.propertyId,
    required this.mediaType,
    required this.objectKey,
    required this.contentType,
    required this.fileSize,
    required this.expiresAt,
  });

  bool get isExpired => !expiresAt.isAfter(DateTime.now());

  Duration get remainingTime {
    final remaining = expiresAt.difference(DateTime.now());

    return remaining.isNegative ? Duration.zero : remaining;
  }

  factory MediaUploadSession.fromMap(Map<String, dynamic> map) {
    return MediaUploadSession(
      sessionId: map['sessionId'] as String,

      mediaId: map['mediaId'] as String,

      propertyId: map['propertyId'] as String,

      mediaType: map['mediaType'] as String,

      objectKey: map['objectKey'] as String,

      contentType: map['contentType'] as String,

      fileSize: map['fileSize'] as int,

      expiresAt: DateTime.parse(map['expiresAt'] as String),
    );
  }
}

// ==========================================
// SIGNED UPLOAD AUTHORIZATION
// ==========================================

class MediaUploadAuthorization {
  final String sessionId;

  final String mediaId;

  final String propertyId;

  final Uri url;

  final String method;

  final Map<String, String> headers;

  final Map<String, String> fields;

  final int contentLength;

  final int expiresIn;

  const MediaUploadAuthorization({
    required this.sessionId,
    required this.mediaId,
    required this.propertyId,
    required this.url,
    required this.method,
    required this.headers,
    required this.fields,
    required this.contentLength,
    required this.expiresIn,
  });

  factory MediaUploadAuthorization.fromMap(Map<String, dynamic> map) {
    final upload = Map<String, dynamic>.from(map['upload'] as Map);

    final url = Uri.parse(upload['url'] as String);

    if (url.scheme != 'https' ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasFragment) {
      throw const FormatException('Invalid signed upload URL.');
    }

    final method = upload['method'] as String;

    if (method != 'POST') {
      throw const FormatException('Invalid upload method.');
    }

    final contentLength = upload['contentLength'] as int;

    final expiresIn = upload['expiresIn'] as int;

    if (contentLength <= 0 || expiresIn <= 0) {
      throw const FormatException('Invalid upload authorization.');
    }

    final rawFields = upload['fields'] as Map?;

    if (rawFields == null || rawFields.isEmpty) {
      throw const FormatException('Missing upload authorization fields.');
    }

    return MediaUploadAuthorization(
      sessionId: map['sessionId'] as String,

      mediaId: map['mediaId'] as String,

      propertyId: map['propertyId'] as String,

      url: url,

      method: method,

      headers: Map.unmodifiable(
        Map<String, String>.from(upload['headers'] as Map? ?? const {}),
      ),

      fields: Map.unmodifiable(Map<String, String>.from(rawFields)),

      contentLength: contentLength,

      expiresIn: expiresIn,
    );
  }
}

// ==========================================
// UPLOAD COMPLETION RESULT
// ==========================================

class MediaUploadCompletion {
  final String sessionId;

  final String mediaId;

  final String propertyId;

  final String status;

  final int? fileSize;

  final int? width;

  final int? height;

  final String? contentType;

  const MediaUploadCompletion({
    required this.sessionId,
    required this.mediaId,
    required this.propertyId,
    required this.status,
    this.fileSize,
    this.width,
    this.height,
    this.contentType,
  });

  bool get isReady => status == 'ready';

  factory MediaUploadCompletion.fromMap(Map<String, dynamic> map) {
    return MediaUploadCompletion(
      sessionId: map['sessionId'] as String,

      mediaId: map['mediaId'] as String,

      propertyId: map['propertyId'] as String,

      status: map['status'] as String,

      fileSize: map['fileSize'] as int?,

      width: map['width'] as int?,

      height: map['height'] as int?,

      contentType: map['contentType'] as String?,
    );
  }
}
