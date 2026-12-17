import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/firebase_environment.dart';
import '../../../core/media/media_config.dart';

import '../models/media_api_exception.dart';
import '../models/media_api_models.dart';
import '../models/prepared_media.dart';
import '../models/media_viewing_url.dart';
import '../models/media_action_result.dart';

typedef MediaTokenProvider = Future<String?> Function(bool forceRefresh);

class MediaApiService {
  final http.Client _client;

  final bool _ownsClient;

  final MediaTokenProvider _tokenProvider;

  final String _baseUrl;

  static const Duration _requestTimeout = Duration(seconds: 30);

  static const Duration _completionTimeout = Duration(minutes: 13);

  MediaApiService({
    http.Client? client,
    MediaTokenProvider? tokenProvider,
    String? baseUrl,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _tokenProvider = tokenProvider ?? _firebaseToken,
       _baseUrl = baseUrl ?? MediaConfig.apiBaseUrl;

  // ========================================
  // FIREBASE AUTHENTICATION
  // ========================================

  static Future<String?> _firebaseToken(bool forceRefresh) async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return null;
    }

    return user.getIdToken(forceRefresh);
  }

  Future<String> _getToken({bool forceRefresh = false}) async {
    try {
      final token = await _tokenProvider(forceRefresh).timeout(_requestTimeout);

      if (token == null || token.isEmpty) {
        throw const MediaApiException(
          message: 'Please sign in to continue.',

          code: 'AUTH_REQUIRED',

          statusCode: 401,
        );
      }

      return token;
    } on MediaApiException {
      rethrow;
    } on TimeoutException {
      throw const MediaApiException(
        message: 'Authentication request timed out.',

        code: 'REQUEST_TIMEOUT',
      );
    } catch (_) {
      throw const MediaApiException(
        message: 'Unable to verify your session. Please sign in again.',

        code: 'AUTH_TOKEN_ERROR',

        statusCode: 401,
      );
    }
  }

  // ========================================
  // BUILD API URL
  // ========================================

  Uri _buildUri(String endpoint) {
    final base = _baseUrl.trim().replaceAll(RegExp(r'/+$'), '');

    if (base.isEmpty) {
      throw const MediaApiException(
        message: 'Media API is not configured.',

        code: 'API_NOT_CONFIGURED',
      );
    }

    final parsed = Uri.tryParse(base);

    if (parsed == null ||
        parsed.host.isEmpty ||
        parsed.userInfo.isNotEmpty ||
        parsed.hasQuery ||
        parsed.hasFragment ||
        (parsed.path.isNotEmpty && parsed.path != '/')) {
      throw const MediaApiException(
        message: 'Invalid Media API address.',

        code: 'INVALID_API_URL',
      );
    }

    final localDevelopment =
        !kReleaseMode &&
        parsed.scheme == 'http' &&
        FirebaseEnvironment.isDevelopmentHost(parsed.host);

    if (parsed.scheme != 'https' && !localDevelopment) {
      throw const MediaApiException(
        message: 'A secure Media API connection is required.',

        code: 'INSECURE_API_URL',
      );
    }

    return Uri.parse('$base$endpoint');
  }

  // ========================================
  // VALIDATE IDENTIFIERS
  // ========================================

  String _propertyId(String value) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(value)) {
      throw const MediaApiException(
        message: 'Invalid property ID.',

        code: 'INVALID_PROPERTY_ID',

        statusCode: 400,
      );
    }

    return value;
  }

  String _sessionId(String value) {
    if (!RegExp(
      r'^[0-9a-fA-F]{8}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{12}$',
    ).hasMatch(value)) {
      throw const MediaApiException(
        message: 'Invalid upload session ID.',

        code: 'INVALID_SESSION_ID',

        statusCode: 400,
      );
    }

    return value;
  }

  // ========================================
  // AUTHENTICATED HTTP REQUEST
  // ========================================

  Future<Map<String, dynamic>> _request({
    required String method,

    required String endpoint,

    Map<String, dynamic>? body,

    Duration timeout = _requestTimeout,
  }) async {
    final uri = _buildUri(endpoint);

    final token = await _getToken();

    var response = await _send(
      method: method,

      uri: uri,

      token: token,

      body: body,

      timeout: timeout,
    );

    // Only retry read-only requests.
    // Retrying session creation automatically
    // could create duplicate reservations.

    if (response.statusCode == 401 && method == 'GET') {
      final refreshedToken = await _getToken(forceRefresh: true);

      response = await _send(
        method: method,

        uri: uri,

        token: refreshedToken,

        body: body,

        timeout: timeout,
      );
    }

    return _decodeResponse(response);
  }

  Future<http.Response> _send({
    required String method,

    required Uri uri,

    required String token,

    required Duration timeout,

    Map<String, dynamic>? body,
  }) async {
    try {
      final request = http.Request(method, uri);

      request.followRedirects = false;

      request.headers.addAll({
        'Authorization': 'Bearer $token',

        'Accept': 'application/json',

        if (body != null) 'Content-Type': 'application/json',
      });

      if (body != null) {
        request.body = jsonEncode(body);
      }

      return await (() async {
        final response = await _client.send(request);

        return http.Response.fromStream(response);
      })().timeout(timeout);
    } on TimeoutException {
      throw const MediaApiException(
        message: 'The media server took too long to respond.',

        code: 'REQUEST_TIMEOUT',
      );
    } on http.ClientException {
      throw const MediaApiException(
        message: 'Unable to connect to the media server.',

        code: 'NETWORK_ERROR',
      );
    }
  }

  // ========================================
  // DECODE BACKEND RESPONSE
  // ========================================

  Map<String, dynamic> _decodeResponse(http.Response response) {
    Map<String, dynamic>? data;

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));

      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {
      // Handle invalid or non-JSON responses
      // without exposing raw server output.
    }

    final status = response.statusCode;

    if (status < 200 || status >= 300 || data?['success'] == false) {
      final serverCode = data?['code'];

      final serverMessage = data?['message'];

      throw MediaApiException(
        message:
            status >= 500 &&
                serverCode != 'UPLOAD_DISABLED' &&
                serverCode != 'DELETION_DISABLED'
            ? 'The media service is temporarily unavailable.'
            : serverMessage is String
            ? serverMessage
            : _defaultErrorMessage(status),

        code: serverCode is String ? serverCode : 'HTTP_$status',

        statusCode: status,
      );
    }

    if (data == null || data['success'] != true) {
      throw const MediaApiException(
        message: 'The media server returned an invalid response.',

        code: 'INVALID_RESPONSE',
      );
    }

    return data;
  }

  String _defaultErrorMessage(int status) {
    switch (status) {
      case 400:
        return 'Invalid media request.';

      case 401:
        return 'Please sign in again.';

      case 403:
        return 'You do not have permission.';

      case 404:
        return 'The requested media was not found.';

      case 409:
        return 'The media request conflicts with its current state.';

      case 410:
        return 'The upload session has expired.';

      case 422:
        return 'The uploaded file could not be verified.';

      case 429:
        return 'Too many requests. Please try again later.';

      default:
        return 'Unable to complete the media request.';
    }
  }

  T _parse<T>(T Function() parser) {
    try {
      return parser();
    } catch (_) {
      throw const MediaApiException(
        message: 'The media server returned unexpected data.',

        code: 'INVALID_RESPONSE',
      );
    }
  }

  // ========================================
  // GET MEDIA CONFIGURATION
  // ========================================

  Future<MediaApiConfig> getConfig() async {
    final response = await _request(
      method: 'GET',

      endpoint: '/api/media/config',
    );

    return _parse(() => MediaApiConfig.fromMap(response));
  }

  // ========================================
  // GET PROPERTY QUOTA
  // ========================================

  Future<PropertyMediaQuota> getPropertyQuota(String propertyId) async {
    final id = _propertyId(propertyId);

    final response = await _request(
      method: 'GET',

      endpoint: '/api/media/quota/$id',
    );

    return _parse(
      () => PropertyMediaQuota.fromMap(
        Map<String, dynamic>.from(response['quota'] as Map),
      ),
    );
  }

  // ========================================
  // CHECK UPLOAD ELIGIBILITY
  // ========================================

  Future<Map<String, dynamic>> authorizeMedia({
    required String propertyId,

    required PreparedMedia media,
  }) {
    final id = _propertyId(propertyId);

    return _request(
      method: 'POST',

      endpoint: '/api/media/authorize',

      body: media.toUploadRequest(propertyId: id),
    );
  }

  // ========================================
  // CREATE UPLOAD SESSION
  // ========================================

  Future<MediaUploadSession> createSession({
    required String propertyId,

    required PreparedMedia media,
  }) async {
    final id = _propertyId(propertyId);

    final response = await _request(
      method: 'POST',

      endpoint: '/api/media/sessions',

      body: media.toUploadRequest(propertyId: id),
    );

    return _parse(
      () => MediaUploadSession.fromMap(
        Map<String, dynamic>.from(response['session'] as Map),
      ),
    );
  }

  // ========================================
  // REQUEST SIGNED UPLOAD URL
  // ========================================

  Future<MediaUploadAuthorization> getUploadUrl(String sessionId) async {
    final id = _sessionId(sessionId);

    final response = await _request(
      method: 'POST',

      endpoint: '/api/media/sessions/$id/upload-url',

      body: const {},
    );

    return _parse(() => MediaUploadAuthorization.fromMap(response));
  }

  // ========================================
  // COMPLETE UPLOAD
  // ========================================

  Future<MediaUploadCompletion> completeUpload(String sessionId) async {
    final id = _sessionId(sessionId);

    final response = await _request(
      method: 'POST',

      endpoint: '/api/media/sessions/$id/complete',

      body: const {},

      timeout: _completionTimeout,
    );

    return _parse(
      () => MediaUploadCompletion.fromMap(
        Map<String, dynamic>.from(response['media'] as Map),
      ),
    );
  }

  Future<bool> cancelUpload(String sessionId) async {
    final id = _sessionId(sessionId);

    final response = await _request(
      method: 'POST',
      endpoint: '/api/media/sessions/$id/cancel',
      body: const {},
    );

    return response['success'] == true && response['cancelled'] == true;
  }

  // ========================================
  // MEDIA ITEM ENDPOINT
  // ========================================

  // ========================================
  // MEDIA ITEM ENDPOINT
  // ========================================

  String _mediaItemPath({
    required String propertyId,
    required String mediaId,
    required String action,
  }) {
    final pattern = RegExp(r'^[A-Za-z0-9_-]{1,128}$');

    if (!pattern.hasMatch(propertyId) || !pattern.hasMatch(mediaId)) {
      throw const MediaApiException(
        message: 'Invalid media reference.',
        code: 'INVALID_MEDIA_REFERENCE',
        statusCode: 400,
      );
    }

    return '/api/media/properties/'
        '$propertyId/items/$mediaId/$action';
  }

  // ========================================
  // GET PRIVATE VIEWING URL
  // ========================================

  Future<MediaViewingUrl> getMediaViewingUrl({
    required String propertyId,
    required String mediaId,
  }) async {
    final response = await _request(
      method: 'GET',

      endpoint: _mediaItemPath(
        propertyId: propertyId,
        mediaId: mediaId,
        action: 'view-url',
      ),
    );

    final result = _parse(
      () => MediaViewingUrl.fromMap(
        Map<String, dynamic>.from(response['media'] as Map),
      ),
    );

    if (result.propertyId != propertyId ||
        result.mediaId != mediaId ||
        result.isExpired) {
      throw const MediaApiException(
        message: 'Invalid media viewing response.',
        code: 'INVALID_RESPONSE',
      );
    }

    return result;
  }

  // ========================================
  // UPDATE STORED CAPTION
  // ========================================

  Future<MediaActionResult> updateMediaCaption({
    required String propertyId,
    required String mediaId,
    required String caption,
  }) async {
    final normalized = caption.trim();

    if (normalized.length > 500) {
      throw const MediaApiException(
        message: 'Caption cannot exceed 500 characters.',
        code: 'INVALID_CAPTION',
        statusCode: 400,
      );
    }

    final response = await _request(
      method: 'POST',

      endpoint: _mediaItemPath(
        propertyId: propertyId,
        mediaId: mediaId,
        action: 'caption',
      ),

      body: {'caption': normalized},
    );

    final result = _parseMediaAction(response, propertyId, mediaId);

    if (result.caption != normalized) {
      throw const MediaApiException(
        message: 'Invalid caption response.',
        code: 'INVALID_RESPONSE',
      );
    }

    return result;
  }

  // ========================================
  // SET COVER PHOTOGRAPH
  // ========================================

  Future<MediaActionResult> setCoverPhotograph({
    required String propertyId,
    required String mediaId,
  }) async {
    final response = await _request(
      method: 'POST',

      endpoint: _mediaItemPath(
        propertyId: propertyId,
        mediaId: mediaId,
        action: 'cover',
      ),

      body: const {},
    );

    final result = _parseMediaAction(response, propertyId, mediaId);

    if (result.isCover != true) {
      throw const MediaApiException(
        message: 'Invalid cover response.',
        code: 'INVALID_RESPONSE',
      );
    }

    return result;
  }

  // ========================================
  // REQUEST MEDIA DELETION
  // ========================================

  Future<MediaActionResult> deleteMedia({
    required String propertyId,
    required String mediaId,
  }) async {
    final response = await _request(
      method: 'POST',

      endpoint: _mediaItemPath(
        propertyId: propertyId,
        mediaId: mediaId,
        action: 'delete',
      ),

      body: const {},
    );

    final result = _parseMediaAction(response, propertyId, mediaId);

    if (!result.deletionAccepted) {
      throw const MediaApiException(
        message: 'Invalid deletion response.',
        code: 'INVALID_RESPONSE',
      );
    }

    return result;
  }

  // ========================================
  // VALIDATE ACTION RESPONSE
  // ========================================

  MediaActionResult _parseMediaAction(
    Map<String, dynamic> response,
    String propertyId,
    String mediaId,
  ) {
    final result = _parse(
      () => MediaActionResult.fromMap(
        Map<String, dynamic>.from(response['media'] as Map),
      ),
    );

    if (result.propertyId != propertyId || result.mediaId != mediaId) {
      throw const MediaApiException(
        message: 'Media reference mismatch.',
        code: 'INVALID_RESPONSE',
      );
    }

    return result;
  }

  // ========================================
  // RELEASE HTTP CLIENT
  // ========================================

  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
