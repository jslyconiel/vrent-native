import 'dart:async';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/media_api_exception.dart';
import '../models/media_api_models.dart';

typedef StorageProgressCallback = void Function(int bytesSent, int totalBytes);

class StorageUploadService {
  final http.Client _client;

  final bool _ownsClient;

  final String? _allowedStorageHost;

  static const Duration _uploadTimeout = Duration(minutes: 2);

  static const Set<String> _allowedFields = {
    'api_key',
    'timestamp',
    'signature',
    'public_id',
    'type',
  };

  static const List<String> _requiredFields = [
    'api_key',
    'timestamp',
    'signature',
    'public_id',
    'type',
  ];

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
        : host == 'api.cloudinary.com' || host.endsWith('.cloudinary.com');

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

    if (authorization.method != 'POST') {
      throw const MediaApiException(
        message: 'Invalid storage upload method.',
        code: 'INVALID_UPLOAD_METHOD',
      );
    }

    if (authorization.headers.isNotEmpty) {
      throw const MediaApiException(
        message: 'Unsupported storage authorization header.',
        code: 'INVALID_UPLOAD_HEADERS',
      );
    }

    if (authorization.fields.isEmpty) {
      throw const MediaApiException(
        message: 'Missing storage upload authorization.',
        code: 'INVALID_UPLOAD_FIELDS',
      );
    }

    for (final entry in authorization.fields.entries) {
      if (!_allowedFields.contains(entry.key) || entry.value.isEmpty) {
        throw const MediaApiException(
          message: 'Unsupported storage authorization field.',
          code: 'INVALID_UPLOAD_FIELDS',
        );
      }
    }

    for (final field in _requiredFields) {
      if (!authorization.fields.containsKey(field)) {
        throw const MediaApiException(
          message: 'Missing storage upload authorization field.',
          code: 'INVALID_UPLOAD_FIELDS',
        );
      }
    }

    if (bytes.isEmpty || bytes.lengthInBytes != authorization.contentLength) {
      throw const MediaApiException(
        message: 'File size does not match the upload authorization.',
        code: 'FILE_SIZE_MISMATCH',
      );
    }

    if (contentType.trim().isEmpty) {
      throw const MediaApiException(
        message: 'File content type does not match authorization.',
        code: 'CONTENT_TYPE_MISMATCH',
      );
    }
  }

  String _fileName({
    required String publicId,
    required String contentType,
  }) {
    final lastSegment = publicId.split('/').last;

    if (lastSegment.contains('.')) return lastSegment;

    final extension = switch (contentType.toLowerCase()) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      'video/mp4' => 'mp4',
      'video/quicktime' => 'mov',
      'video/webm' => 'webm',
      _ => 'bin',
    };

    return '$lastSegment.$extension';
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

    final MediaType mediaType;

    try {
      mediaType = MediaType.parse(contentType);
    } on FormatException {
      throw const MediaApiException(
        message: 'File content type does not match authorization.',
        code: 'CONTENT_TYPE_MISMATCH',
      );
    }

    final request = http.MultipartRequest('POST', authorization.url);

    request.followRedirects = false;

    request.headers['Accept'] = 'application/json';

    request.fields.addAll(authorization.fields);

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: _fileName(
          publicId: authorization.fields['public_id']!,
          contentType: contentType,
        ),
        contentType: mediaType,
      ),
    );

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

      case 420:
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
