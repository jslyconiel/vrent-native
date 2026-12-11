import 'package:cloud_firestore/cloud_firestore.dart';

// ==========================================
// MEDIA TYPES
// ==========================================

enum PropertyMediaType { image, video, panorama }

extension PropertyMediaTypeExtension on PropertyMediaType {
  String get value => name;

  String get label {
    switch (this) {
      case PropertyMediaType.image:
        return 'Photograph';

      case PropertyMediaType.video:
        return 'Video walkthrough';

      case PropertyMediaType.panorama:
        return '360° virtual tour';
    }
  }
}

// ==========================================
// MEDIA STATUS
// ==========================================

enum PropertyMediaStatus {
  pending,
  processing,
  ready,
  failed,
  deleting,
  deleted,
}

extension PropertyMediaStatusExtension on PropertyMediaStatus {
  String get value => name;

  String get label {
    switch (this) {
      case PropertyMediaStatus.pending:
        return 'Awaiting upload';

      case PropertyMediaStatus.processing:
        return 'Processing';

      case PropertyMediaStatus.ready:
        return 'Ready';

      case PropertyMediaStatus.failed:
        return 'Failed';

      case PropertyMediaStatus.deleting:
        return 'Removing';

      case PropertyMediaStatus.deleted:
        return 'Deleted';
    }
  }
}

// ==========================================
// PROPERTY MEDIA MODEL
// ==========================================

class PropertyMedia {
  final String id;

  final String propertyId;

  final String ownerId;

  final PropertyMediaType type;

  final PropertyMediaStatus status;

  final String objectKey;

  final String thumbnailObjectKey;

  final String fileName;

  final String contentType;

  final int fileSize;

  final int width;

  final int height;

  final int durationSeconds;

  final String caption;

  final String errorMessage;

  final int sortOrder;

  final bool isCover;

  final DateTime? createdAt;

  final DateTime? updatedAt;

  final DateTime? uploadedAt;

  final DateTime? expiresAt;

  const PropertyMedia({
    required this.id,
    required this.propertyId,
    required this.ownerId,
    required this.type,
    required this.objectKey,
    required this.fileName,
    required this.contentType,
    required this.fileSize,
    this.status = PropertyMediaStatus.pending,
    this.thumbnailObjectKey = '',
    this.width = 0,
    this.height = 0,
    this.durationSeconds = 0,
    this.caption = '',
    this.errorMessage = '',
    this.sortOrder = 0,
    this.isCover = false,
    this.createdAt,
    this.updatedAt,
    this.uploadedAt,
    this.expiresAt,
  });

  // ========================================
  // MEDIA GETTERS
  // ========================================

  bool get isImage => type == PropertyMediaType.image;

  bool get isVideo => type == PropertyMediaType.video;

  bool get isPanorama => type == PropertyMediaType.panorama;

  bool get isPending => status == PropertyMediaStatus.pending;

  bool get isProcessing => status == PropertyMediaStatus.processing;

  bool get isReady => status == PropertyMediaStatus.ready;

  bool get isFailed => status == PropertyMediaStatus.failed;

  bool get isDeleting => status == PropertyMediaStatus.deleting;

  bool get isDeleted => status == PropertyMediaStatus.deleted;

  bool get canDisplay => isReady;

  bool get canSetAsCover => isImage && isReady;

  bool get hasThumbnail => thumbnailObjectKey.trim().isNotEmpty;

  bool get hasDimensions => width > 0 && height > 0;

  bool get isExpired {
    if (expiresAt == null) {
      return false;
    }

    return isPending && DateTime.now().isAfter(expiresAt!);
  }

  double get aspectRatio {
    if (!hasDimensions) {
      return 16 / 9;
    }

    return width / height;
  }

  double get fileSizeMB => fileSize / (1024 * 1024);

  String get formattedFileSize {
    if (fileSize < 1024) {
      return '$fileSize B';
    }

    if (fileSize < 1024 * 1024) {
      return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    }

    return '${fileSizeMB.toStringAsFixed(1)} MB';
  }

  String get formattedDuration {
    final duration = Duration(seconds: durationSeconds);

    final hours = duration.inHours;

    final minutes = duration.inMinutes.remainder(60);

    final seconds = duration.inSeconds.remainder(60);

    final minuteText = minutes.toString().padLeft(2, '0');

    final secondText = seconds.toString().padLeft(2, '0');

    if (hours > 0) {
      return '$hours:$minuteText:$secondText';
    }

    return '$minuteText:$secondText';
  }

  // ========================================
  // FIRESTORE DESERIALIZATION
  // ========================================

  factory PropertyMedia.fromMap(String id, Map<String, dynamic> data) {
    return PropertyMedia(
      id: id,

      propertyId: _requiredString(data, 'propertyId'),

      ownerId: _requiredString(data, 'ownerId'),

      type: _parseType(data['type']),

      status: _parseStatus(data['status']),

      objectKey: _requiredString(data, 'objectKey'),

      thumbnailObjectKey: _optionalString(data['thumbnailObjectKey']),

      fileName: _requiredString(data, 'fileName'),

      contentType: _requiredString(data, 'contentType'),

      fileSize: _requiredPositiveInt(data, 'fileSize'),

      width: _optionalNonNegativeInt(data['width']),

      height: _optionalNonNegativeInt(data['height']),

      durationSeconds: _optionalNonNegativeInt(data['durationSeconds']),

      caption: _optionalString(data['caption']),

      errorMessage: _optionalString(data['errorMessage']),

      sortOrder: _optionalNonNegativeInt(data['sortOrder']),

      isCover: data['isCover'] == true,

      createdAt: _parseDate(data['createdAt']),

      updatedAt: _parseDate(data['updatedAt']),

      uploadedAt: _parseDate(data['uploadedAt']),

      expiresAt: _parseDate(data['expiresAt']),
    );
  }

  // ========================================
  // FIRESTORE SERIALIZATION
  // ========================================

  Map<String, dynamic> toMap() {
    return {
      'propertyId': propertyId,
      'ownerId': ownerId,
      'type': type.value,
      'status': status.value,
      'objectKey': objectKey,
      'thumbnailObjectKey': thumbnailObjectKey,
      'fileName': fileName,
      'contentType': contentType,
      'fileSize': fileSize,
      'width': width,
      'height': height,
      'durationSeconds': durationSeconds,
      'caption': caption,
      'errorMessage': errorMessage,
      'sortOrder': sortOrder,
      'isCover': isCover,

      'createdAt': _toTimestamp(createdAt),
      'updatedAt': _toTimestamp(updatedAt),
      'uploadedAt': _toTimestamp(uploadedAt),
      'expiresAt': _toTimestamp(expiresAt),
    };
  }

  // ========================================
  // PARSING HELPERS
  // ========================================

  static PropertyMediaType _parseType(dynamic value) {
    switch (value) {
      case 'image':
        return PropertyMediaType.image;

      case 'video':
        return PropertyMediaType.video;

      case 'panorama':
        return PropertyMediaType.panorama;

      default:
        throw FormatException('Invalid property media type: $value');
    }
  }

  static PropertyMediaStatus _parseStatus(dynamic value) {
    switch (value) {
      case 'pending':
        return PropertyMediaStatus.pending;

      case 'processing':
        return PropertyMediaStatus.processing;

      case 'ready':
        return PropertyMediaStatus.ready;

      case 'failed':
        return PropertyMediaStatus.failed;

      case 'deleting':
        return PropertyMediaStatus.deleting;

      case 'deleted':
        return PropertyMediaStatus.deleted;

      default:
        throw FormatException('Invalid property media status: $value');
    }
  }

  static String _requiredString(Map<String, dynamic> data, String key) {
    final value = data[key];

    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Missing or invalid media field: $key');
    }

    return value;
  }

  static String _optionalString(dynamic value) {
    return value is String ? value : '';
  }

  static int _requiredPositiveInt(Map<String, dynamic> data, String key) {
    final value = data[key];

    if (value is! int || value <= 0) {
      throw FormatException('Invalid positive integer: $key');
    }

    return value;
  }

  static int _optionalNonNegativeInt(dynamic value) {
    if (value is int && value >= 0) {
      return value;
    }

    return 0;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  static Timestamp? _toTimestamp(DateTime? value) {
    if (value == null) {
      return null;
    }

    return Timestamp.fromDate(value);
  }
}
