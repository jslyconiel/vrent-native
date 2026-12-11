import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/media_api_exception.dart';
import '../models/media_api_models.dart';

typedef StorageProgressCallback = void Function(int bytesSent, int totalBytes);

class StorageUploadService {
  final http.Client _client;

  final bool _ownsClient;

  final String? _allowedStorageHost;

  static const Duration _uploadTimeout = Duration(minutes: 2);

  StorageUploadService({http.Client? client, this._allowedStorageHost})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;
  // ========================================
  // VALIDATE SIGNED AUTHORIZATION
  // ========================================

  void _validateAuthorization({
    required MediaUploadAuthorization authorization,
    required Uint8List bytes,
    required String contentType,
  }) {
    final url = authorization.url;

    final host = url.host.toLowerCase();

    final allowedHost = _allowedStorageHost?.toLowerCase();

    final validHost = allowedHost != null
        ? host == allowedHost
        : host.endsWith('.backblazeb2.com');

    if (url.scheme != 'https' ||
        !validHost ||
        url.userInfo.isNotEmpty ||
        url.hasFragment ||
        (url.hasPort && url.port != 443)) {
      throw const MediaApiException(
        message: 'Invalid storage upload address.',
        code: 'INVALID_STORAGE_URL',
      );
    }

    if (authorization.method != 'PUT') {
      throw const MediaApiException(
        message: 'Invalid storage upload method.',
        code: 'INVALID_UPLOAD_METHOD',
      );
    }

    if (bytes.isEmpty || bytes.lengthInBytes != authorization.contentLength) {
      throw const MediaApiException(
        message: 'File size does not match the upload authorization.',
        code: 'FILE_SIZE_MISMATCH',
      );
    }

    String? authorizedContentType;

    for (final entry in authorization.headers.entries) {
      final key = entry.key.toLowerCase();

      if (key == 'content-type') {
        authorizedContentType = entry.value;
      } else if (key == 'content-length') {
        if (entry.value != bytes.lengthInBytes.toString()) {
          throw const MediaApiException(
            message: 'Invalid authorized content length.',
            code: 'INVALID_UPLOAD_HEADERS',
          );
        }
      } else {
        throw const MediaApiException(
          message: 'Unsupported storage authorization header.',
          code: 'INVALID_UPLOAD_HEADERS',
        );
      }
    }

    if (authorizedContentType != contentType) {
      throw const MediaApiException(
        message: 'File content type does not match authorization.',
        code: 'CONTENT_TYPE_MISMATCH',
      );
    }
  }

  // ========================================
  // UPLOAD BINARY DATA
  // ========================================

  Future<void> upload({
    required MediaUploadAuthorization authorization,

    required Uint8List bytes,

    required String contentType,

    StorageProgressCallback? onProgress,
  }) async {
    _validateAuthorization(
      authorization: authorization,
      bytes: bytes,
      contentType: contentType,
    );

    final request = http.Request('PUT', authorization.url);

    request.followRedirects = false;

    request.headers['Content-Type'] = contentType;

    request.bodyBytes = bytes;

    onProgress?.call(0, bytes.lengthInBytes);

    try {
      final response = await (() async {
        final streamed = await _client.send(request);

        return http.Response.fromStream(streamed);
      })().timeout(_uploadTimeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw MediaApiException(
          message: _storageErrorMessage(response.statusCode),

          code: 'STORAGE_UPLOAD_FAILED',

          statusCode: response.statusCode,
        );
      }

      onProgress?.call(bytes.lengthInBytes, bytes.lengthInBytes);
    } on TimeoutException {
      throw const MediaApiException(
        message:
            'The cloud upload timed out. '
            'Its final status is unknown.',

        code: 'UPLOAD_TIMEOUT',
      );
    } on http.ClientException {
      throw const MediaApiException(
        message: 'Unable to connect to cloud storage.',

        code: 'NETWORK_ERROR',
      );
    }
  }

  String _storageErrorMessage(int status) {
    switch (status) {
      case 400:
        return 'Cloud storage rejected the file.';

      case 401:
      case 403:
        return 'Upload authorization is invalid or expired.';

      case 413:
        return 'The file exceeds the storage limit.';

      case 429:
        return 'Cloud storage is temporarily busy.';

      default:
        return 'Unable to upload the file to cloud storage.';
    }
  }

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
