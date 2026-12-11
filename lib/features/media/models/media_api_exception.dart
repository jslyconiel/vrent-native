class MediaApiException implements Exception {
  final String message;
  final String code;
  final int statusCode;

  const MediaApiException({
    required this.message,
    this.code = 'MEDIA_API_ERROR',
    this.statusCode = 0,
  });

  bool get isUnauthorized => statusCode == 401;

  bool get isForbidden => statusCode == 403;

  bool get isNotFound => statusCode == 404;

  bool get isConflict => statusCode == 409;

  bool get isExpired => statusCode == 410;

  bool get isValidationError => statusCode == 400 || statusCode == 422;

  bool get isRateLimited => statusCode == 429;

  bool get isServerError => statusCode >= 500;

  bool get isNetworkError => code == 'NETWORK_ERROR';

  bool get isTimeout => code == 'REQUEST_TIMEOUT';

  bool get isUploadDisabled => code == 'UPLOAD_DISABLED';

  bool get canRetry =>
      isNetworkError || isTimeout || isRateLimited || isServerError;

  @override
  String toString() => message;
}
