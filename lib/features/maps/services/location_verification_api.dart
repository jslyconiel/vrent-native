import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/config/firebase_environment.dart';
import '../../../core/media/media_config.dart';

import '../models/location_verification_status.dart';

class LocationVerificationException implements Exception {
  final String code;

  final String message;

  final int? statusCode;

  const LocationVerificationException({
    required this.code,
    required this.message,
    this.statusCode,
  });

  @override
  String toString() => message;
}

class LocationVerificationApi {
  static const String _configuredUrl = String.fromEnvironment('MEDIA_API_URL');

  static String get _resolvedBaseUrl {
    if (_configuredUrl.trim().isNotEmpty) {
      return _configuredUrl;
    }
    if (MediaConfig.apiBaseUrl.isNotEmpty) {
      return MediaConfig.apiBaseUrl;
    }

    if (!kDebugMode) {
      return '';
    }

    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return 'http://127.0.0.1:8787';
    }

    return 'http://10.0.2.2:8787';
  }

  final FirebaseAuth _auth;

  final http.Client _client;

  final bool _ownsClient;

  final String _baseUrl;

  bool _disposed = false;

  LocationVerificationApi({
    FirebaseAuth? auth,
    http.Client? client,
    String? baseUrl,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _client = client ?? http.Client(),
       _ownsClient = client == null,
       _baseUrl = baseUrl ?? _resolvedBaseUrl;

  Uri _endpoint(String path) {
    final base = Uri.tryParse(_baseUrl);

    if (base == null ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment) {
      throw const LocationVerificationException(
        code: 'invalid_api_url',
        message: 'Location API is not configured.',
      );
    }

    final localDevelopment =
        kDebugMode &&
        base.scheme == 'http' &&
        FirebaseEnvironment.isDevelopmentHost(base.host);

    if (base.scheme != 'https' && !localDevelopment) {
      throw const LocationVerificationException(
        code: 'insecure_api_url',
        message: 'A secure API connection is required.',
      );
    }

    final normalized = _baseUrl.replaceFirst(RegExp(r'/+$'), '');

    return Uri.parse('$normalized$path');
  }

  void _validatePropertyId(String propertyId) {
    if (propertyId.isEmpty ||
        propertyId.length > 128 ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(propertyId)) {
      throw const LocationVerificationException(
        code: 'invalid_property_id',
        message: 'Invalid property ID.',
      );
    }
  }

  Future<Map<String, dynamic>> _request(String method, String path) async {
    if (_disposed) {
      throw const LocationVerificationException(
        code: 'service_disposed',
        message: 'Location service is closed.',
      );
    }

    final uri = _endpoint(path);

    final user = _auth.currentUser;

    if (user == null) {
      throw const LocationVerificationException(
        code: 'authentication_required',
        message: 'Please sign in again.',
        statusCode: 401,
      );
    }

    try {
      final token = await user.getIdToken();

      if (token == null ||
          token.isEmpty ||
          _auth.currentUser?.uid != user.uid ||
          _disposed) {
        throw const LocationVerificationException(
          code: 'authentication_required',
          message: 'Please sign in again.',
          statusCode: 401,
        );
      }

      final request = http.Request(method, uri);

      request.followRedirects = false;

      request.headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/json',
      });

      if (method == 'POST') {
        request.headers['Content-Type'] = 'application/json';

        request.body = '{}';
      }

      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 30));

      if (_disposed || _auth.currentUser?.uid != user.uid) {
        throw const LocationVerificationException(
          code: 'session_changed',
          message: 'Your session has changed.',
        );
      }

      final decoded = jsonDecode(response.body);

      if (decoded is! Map<String, dynamic>) {
        throw const LocationVerificationException(
          code: 'invalid_response',
          message: 'Invalid location API response.',
        );
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded['success'] != true) {
        throw LocationVerificationException(
          code: decoded['code']?.toString() ?? 'request_failed',
          message: decoded['message']?.toString() ?? 'Location request failed.',
          statusCode: response.statusCode,
        );
      }

      final data = decoded['data'];

      if (data is! Map<String, dynamic>) {
        throw const LocationVerificationException(
          code: 'invalid_response',
          message: 'Location response data is missing.',
        );
      }

      return data;
    } on LocationVerificationException {
      rethrow;
    } on TimeoutException {
      throw const LocationVerificationException(
        code: 'request_timeout',
        message: 'The location request timed out.',
      );
    } on FirebaseAuthException {
      throw const LocationVerificationException(
        code: 'authentication_failed',
        message: 'Please sign in again.',
      );
    } on FormatException {
      throw const LocationVerificationException(
        code: 'invalid_response',
        message: 'The server returned an invalid response.',
      );
    } catch (_) {
      throw const LocationVerificationException(
        code: 'connection_failed',
        message: 'Unable to connect to the location service.',
      );
    }
  }

  Future<LocationVerificationConfig> getConfig() async {
    final data = await _request('GET', '/api/location/config');

    return LocationVerificationConfig.fromMap(data);
  }

  Future<PropertyLocationVerification> getStatus(String propertyId) async {
    _validatePropertyId(propertyId);

    final data = await _request(
      'GET',
      '/api/properties/$propertyId/location/status',
    );

    final result = PropertyLocationVerification.fromMap(data);

    if (result.propertyId != propertyId) {
      throw const LocationVerificationException(
        code: 'property_mismatch',
        message: 'Invalid property verification response.',
      );
    }

    return result;
  }

  Future<PropertyLocationVerification> verify(String propertyId) async {
    _validatePropertyId(propertyId);

    await _request('POST', '/api/properties/$propertyId/location/verify');

    // Retrieve the authoritative status after verification.
    return getStatus(propertyId);
  }

  void dispose() {
    _disposed = true;

    if (_ownsClient) {
      _client.close();
    }
  }
}
