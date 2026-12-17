import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:vrent/features/media/models/media_api_exception.dart';
import 'package:vrent/features/media/models/media_api_models.dart';
import 'package:vrent/features/media/models/prepared_media.dart';
import 'package:vrent/features/media/models/property_media.dart';
import 'package:vrent/features/media/services/media_api_service.dart';

void main() {
  const sessionId = '12345678-1234-4234-8234-123456789012';

  const propertyId = 'property-001';

  http.Response jsonResponse(Map<String, dynamic> data, {int status = 200}) {
    return http.Response(
      jsonEncode(data),

      status,

      headers: {'content-type': 'application/json'},
    );
  }

  MediaApiService createService(
    Future<http.Response> Function(http.Request request) handler, {
    MediaTokenProvider? tokenProvider,
    String baseUrl = 'http://127.0.0.1:8787',
  }) {
    final client = MockClient(handler);

    addTearDown(client.close);

    final service = MediaApiService(
      client: client,

      baseUrl: baseUrl,

      tokenProvider: tokenProvider ?? (_) async => 'test-firebase-token',
    );

    addTearDown(service.dispose);

    return service;
  }

  PreparedMedia createMedia() {
    return PreparedMedia(
      id: 'local-media-id',

      fileName: 'bedroom.jpg',

      type: PropertyMediaType.image,

      contentType: 'image/jpeg',

      bytes: Uint8List.fromList([1, 2, 3, 4, 5]),

      originalFileSize: 10,

      width: 800,

      height: 600,

      checksum: 'test-checksum',
    );
  }

  Map<String, dynamic> configResponse() {
    return {
      'success': true,

      'uploadEnabled': false,

      'limits': {
        'image': {'maximumItems': 15, 'maximumBytes': 10485760},
      },

      'maximumPropertyBytes': 534773760,

      'maximumPendingUploads': 5,

      'uploadSessionSeconds': 900,

      'uploadUrlSeconds': 300,
    };
  }

  // ========================================
  // AUTHENTICATION
  // ========================================

  test('Sends Firebase authorization header', () async {
    final service = createService((request) async {
      expect(request.headers['Authorization'], 'Bearer test-firebase-token');

      return jsonResponse(configResponse());
    });

    await service.getConfig();
  });

  test('Reports why cloud uploads are disabled', () async {
    final service = createService((_) async {
      return jsonResponse({
        ...configResponse(),
        'freeTierGuard': {
          'reasons': ['Cloudinary usage could not be verified.'],
        },
      });
    });

    final config = await service.getConfig();

    expect(config.uploadEnabled, isFalse);
    expect(
      config.uploadDisabledReason,
      'Cloudinary usage could not be verified.',
    );
  });

  test('Reports video readiness independently of photo uploads', () async {
    final service = createService((_) async {
      return jsonResponse({
        ...configResponse(),
        'uploadEnabled': true,
        'videoEnabled': false,
        'videoDisabledReason': 'Video processing requires FFmpeg and ffprobe.',
      });
    });

    final config = await service.getConfig();
    expect(config.uploadEnabled, isTrue);
    expect(config.videoEnabled, isFalse);
    expect(config.videoDisabledReason, contains('FFmpeg'));
  });

  test('Older media servers fail closed for video availability', () async {
    final service = createService((_) async => jsonResponse(configResponse()));
    final config = await service.getConfig();
    expect(config.videoEnabled, isFalse);
    expect(config.videoDisabledReason, contains('Update the media server'));
  });

  test('Rejects missing Firebase token', () async {
    final service = createService((_) async {
      fail('HTTP request should not be sent.');
    }, tokenProvider: (_) async => null);

    await expectLater(
      service.getConfig(),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'AUTH_REQUIRED',
        ),
      ),
    );
  });

  test('Refreshes token once for GET 401', () async {
    var requests = 0;

    final service = createService(
      (request) async {
        requests++;

        if (requests == 1) {
          return jsonResponse({'success': false}, status: 401);
        }

        expect(request.headers['Authorization'], 'Bearer refreshed-token');

        return jsonResponse(configResponse());
      },

      tokenProvider: (refresh) async =>
          refresh ? 'refreshed-token' : 'original-token',
    );

    await service.getConfig();

    expect(requests, 2);
  });

  test('Does not retry session creation', () async {
    var requests = 0;

    final service = createService((_) async {
      requests++;

      return jsonResponse({'success': false}, status: 401);
    });

    await expectLater(
      service.createSession(propertyId: propertyId, media: createMedia()),

      throwsA(isA<MediaApiException>()),
    );

    expect(requests, 1);
  });

  // ========================================
  // CONFIGURATION
  // ========================================

  test('Reads media configuration', () async {
    final service = createService((request) async {
      expect(request.method, 'GET');

      expect(request.url.path, '/api/media/config');

      return jsonResponse(configResponse());
    });

    final config = await service.getConfig();

    expect(config.uploadEnabled, isFalse);

    expect(config.maximumPendingUploads, 5);

    expect(config.uploadUrlSeconds, 300);
  });

  // ========================================
  // PROPERTY QUOTA
  // ========================================

  test('Reads property media quota', () async {
    final service = createService((request) async {
      expect(request.url.path, '/api/media/quota/$propertyId');

      return jsonResponse({
        'success': true,

        'quota': {
          'images': {'used': 3, 'maximum': 15, 'remaining': 12},

          'videos': {'used': 0, 'maximum': 2, 'remaining': 2},

          'panoramas': {'used': 1, 'maximum': 8, 'remaining': 7},

          'storage': {
            'usedBytes': 100,
            'maximumBytes': 1000,
            'remainingBytes': 900,
          },

          'pendingUploads': 1,
        },
      });
    });

    final quota = await service.getPropertyQuota(propertyId);

    expect(quota.images.used, 3);

    expect(quota.images.remaining, 12);

    expect(quota.storageUsage, 0.1);

    expect(quota.pendingUploads, 1);
  });

  // ========================================
  // UPLOAD ELIGIBILITY
  // ========================================

  test('Sends media eligibility request', () async {
    final service = createService((request) async {
      expect(request.method, 'POST');

      expect(request.url.path, '/api/media/authorize');

      final body = jsonDecode(request.body);

      expect(body['propertyId'], propertyId);

      expect(body['mediaType'], 'image');

      expect(body['fileSize'], 5);

      return jsonResponse({
        'success': true,
        'eligible': true,
        'uploadEnabled': false,
      });
    });

    final result = await service.authorizeMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result['eligible'], isTrue);
  });

  // ========================================
  // SESSION CREATION
  // ========================================

  test('Creates upload session', () async {
    final service = createService((request) async {
      expect(request.method, 'POST');

      expect(request.url.path, '/api/media/sessions');

      final body = jsonDecode(request.body);

      expect(body['propertyId'], propertyId);

      expect(body['fileName'], 'bedroom.jpg');

      expect(body['fileSize'], 5);

      return jsonResponse({
        'success': true,

        'session': {
          'sessionId': sessionId,

          'mediaId': 'media-001',

          'propertyId': propertyId,

          'mediaType': 'image',

          'objectKey': 'properties/owner/property/image/media.jpg',

          'contentType': 'image/jpeg',

          'fileSize': 5,

          'expiresAt': DateTime.now()
              .add(const Duration(minutes: 15))
              .toUtc()
              .toIso8601String(),
        },
      }, status: 201);
    });

    final session = await service.createSession(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(session.sessionId, sessionId);

    expect(session.isExpired, isFalse);

    expect(session.fileSize, 5);
  });

  // ========================================
  // SIGNED URL
  // ========================================

  test('Reads signed upload authorization', () async {
    final service = createService((request) async {
      expect(request.url.path, '/api/media/sessions/$sessionId/upload-url');

      return jsonResponse({
        'success': true,

        'sessionId': sessionId,

        'mediaId': 'media-001',

        'propertyId': propertyId,

        'upload': {
          'url': 'https://api.cloudinary.com/v1_1/demo/auto/upload',

          'method': 'POST',

          'headers': <String, String>{},

          'fields': {
            'api_key': '123456789012345',

            'timestamp': '173719931',

            'signature': 'test-signature',

            'public_id': 'properties/test/upload',

            'type': 'authenticated',
          },

          'contentLength': 5,

          'expiresIn': 300,
        },
      });
    });

    final authorization = await service.getUploadUrl(sessionId);

    expect(authorization.method, 'POST');

    expect(authorization.url.scheme, 'https');

    expect(authorization.fields['public_id'], 'properties/test/upload');

    expect(authorization.contentLength, 5);

    expect(authorization.expiresIn, 300);
  });

  test('Rejects insecure signed upload URL', () {
    expect(
      () => MediaUploadAuthorization.fromMap({
        'sessionId': sessionId,

        'mediaId': 'media-001',

        'propertyId': propertyId,

        'upload': {
          'url': 'http://api.cloudinary.com/v1_1/demo/auto/upload',

          'method': 'POST',

          'headers': <String, String>{},

          'fields': <String, String>{
            'api_key': '123456789012345',

            'timestamp': '173719931',

            'signature': 'test-signature',

            'public_id': 'properties/test/upload',

            'type': 'authenticated',
          },

          'contentLength': 5,

          'expiresIn': 300,
        },
      }),

      throwsFormatException,
    );
  });

  // ========================================
  // UPLOAD COMPLETION
  // ========================================

  test('Reads completed upload result', () async {
    final service = createService((request) async {
      expect(request.url.path, '/api/media/sessions/$sessionId/complete');

      return jsonResponse({
        'success': true,

        'media': {
          'sessionId': sessionId,

          'mediaId': 'media-001',

          'propertyId': propertyId,

          'status': 'ready',

          'fileSize': 4,

          'width': 800,

          'height': 600,

          'contentType': 'image/webp',
        },
      });
    });

    final result = await service.completeUpload(sessionId);

    expect(result.isReady, isTrue);

    expect(result.width, 800);

    expect(result.contentType, 'image/webp');
  });

  // ========================================
  // ERROR HANDLING
  // ========================================

  test('Handles disabled uploads', () async {
    final service = createService(
      (_) async => jsonResponse({
        'success': false,

        'code': 'UPLOAD_DISABLED',

        'message': 'Uploads are disabled.',
      }, status: 503),
    );

    await expectLater(
      service.createSession(propertyId: propertyId, media: createMedia()),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.isUploadDisabled,
          'isUploadDisabled',
          true,
        ),
      ),
    );
  });

  test('Handles forbidden access', () async {
    final service = createService(
      (_) async => jsonResponse({
        'success': false,

        'code': 'ACCESS_DENIED',

        'message': 'Property access denied.',
      }, status: 403),
    );

    await expectLater(
      service.getPropertyQuota(propertyId),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.isForbidden,
          'isForbidden',
          true,
        ),
      ),
    );
  });

  test('Handles expired upload session', () async {
    final service = createService(
      (_) async => jsonResponse({
        'success': false,

        'code': 'SESSION_EXPIRED',

        'message': 'Upload session expired.',
      }, status: 410),
    );

    await expectLater(
      service.getUploadUrl(sessionId),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.isExpired,
          'isExpired',
          true,
        ),
      ),
    );
  });

  test('Handles invalid JSON response', () async {
    final service = createService(
      (_) async => http.Response('<html>Invalid response</html>', 200),
    );

    await expectLater(
      service.getConfig(),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_RESPONSE',
        ),
      ),
    );
  });

  test('Rejects invalid property ID', () async {
    final service = createService((_) async {
      fail('HTTP request should not be sent.');
    });

    await expectLater(
      service.getPropertyQuota('../invalid'),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_PROPERTY_ID',
        ),
      ),
    );
  });

  test('Rejects invalid session ID', () async {
    final service = createService((_) async {
      fail('HTTP request should not be sent.');
    });

    await expectLater(
      service.getUploadUrl('invalid-session'),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_SESSION_ID',
        ),
      ),
    );
  });

  test('Rejects unconfigured API address', () async {
    final service = createService((_) async {
      fail('HTTP request should not be sent.');
    }, baseUrl: '');

    await expectLater(
      service.getConfig(),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'API_NOT_CONFIGURED',
        ),
      ),
    );
  });

  test('Rejects insecure remote API address', () async {
    final service = createService((_) async {
      fail('HTTP request should not be sent.');
    }, baseUrl: 'http://example.com');

    await expectLater(
      service.getConfig(),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'INSECURE_API_URL',
        ),
      ),
    );
  });

  test('Handles network connection failure', () async {
    final service = createService((_) async {
      throw http.ClientException('Connection refused');
    });

    await expectLater(
      service.getConfig(),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.isNetworkError,
          'isNetworkError',
          true,
        ),
      ),
    );
  });
}
