class MediaConfig {
  MediaConfig._();

  // ========================================
  // API CONFIGURATION
  // ========================================

  static const String apiBaseUrl = String.fromEnvironment(
    'MEDIA_API_URL',
    defaultValue: '',
  );

  static bool get isConfigured => apiBaseUrl.trim().isNotEmpty;

  // ========================================
  // PROPERTY MEDIA LIMITS
  // ========================================

  static const int maximumImages = 15;

  static const int maximumVideos = 2;

  static const int maximumPanoramas = 8;

  static const int maximumImageBytes = 10 * 1024 * 1024;

  static const int maximumVideoBytes = 100 * 1024 * 1024;

  static const int maximumPanoramaBytes = 20 * 1024 * 1024;

  // ========================================
  // IMAGE PROCESSING
  // ========================================

  static const int imageMaximumWidth = 1920;

  static const int imageMaximumHeight = 1920;

  static const int imageQuality = 85;

  static const int thumbnailWidth = 480;

  static const int thumbnailQuality = 75;

  // ========================================
  // SUPPORTED FILE TYPES
  // ========================================

  static const List<String> imageExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  static const List<String> videoExtensions = ['mp4', 'webm'];

  static const List<String> panoramaExtensions = ['jpg', 'jpeg', 'png', 'webp'];

  static const List<String> imageMimeTypes = [
    'image/jpeg',
    'image/png',
    'image/webp',
  ];

  static const List<String> videoMimeTypes = ['video/mp4', 'video/webm'];

  // ========================================
  // NETWORK CONFIGURATION
  // ========================================

  static const Duration requestTimeout = Duration(seconds: 30);

  static const Duration imageUploadTimeout = Duration(minutes: 2);

  static const Duration videoUploadTimeout = Duration(minutes: 10);

  // ========================================
  // FIRESTORE CONFIGURATION
  // ========================================

  static const String propertiesCollection = 'rooms';

  static const String mediaCollection = 'media';

  // ========================================
  // USER-FRIENDLY FILE SIZE
  // ========================================

  static String formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }

    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }

    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
