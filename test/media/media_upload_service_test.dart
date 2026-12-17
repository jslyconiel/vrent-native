import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:vrent/features/media/models/media_api_models.dart';
import 'package:vrent/features/media/models/media_api_exception.dart';
import 'package:vrent/features/media/models/media_upload_progress.dart';
import 'package:vrent/features/media/models/prepared_media.dart';
import 'package:vrent/features/media/models/property_media.dart';

import 'package:vrent/features/media/services/media_api_service.dart';
import 'package:vrent/features/media/services/media_upload_service.dart';
import 'package:vrent/features/media/services/storage_upload_service.dart';

void main() {
  const propertyId = 'property-001';

  const sessionId = '12345678-1234-4234-8234-123456789012';

  const mediaId = 'media-001';

  const storageHost = 'api.cloudinary.com';

  PreparedMedia createMedia({
    String id = 'local-001',
    bool invalidChecksum = false,
  }) {
    final bytes = Uint8List.fromList([1, 2, 3, 4, 5]);

    return PreparedMedia(
      id: id,

      fileName: '$id.jpg',

      type: PropertyMediaType.image,

      contentType: 'image/jpeg',

      bytes: bytes,

      originalFileSize: 10,

      width: 800,

      height: 600,

      checksum: invalidChecksum
          ? 'invalid-checksum'
          : sha256.convert(bytes).toString(),
    );
  }

  http.Response jsonResponse(Map<String, dynamic> data, {int status = 200}) {
    return http.Response(
      jsonEncode(data),
      status,
      headers: {'content-type': 'application/json'},
    );
  }

  bool containsBytes(List<int> source, List<int> target) {
    if (target.isEmpty) return true;

    for (var index = 0; index <= source.length - target.length; index++) {
      var matches = true;

      for (var offset = 0; offset < target.length; offset++) {
        if (source[index + offset] != target[offset]) {
          matches = false;

          break;
        }
      }

      if (matches) return true;
    }

    return false;
  }

  MediaUploadAuthorization authorization({
    String host = storageHost,
    int contentLength = 5,
    String method = 'POST',
    Map<String, String> headers = const {},
    Map<String, String>? fields,
  }) {
    return MediaUploadAuthorization(
      sessionId: sessionId,

      mediaId: mediaId,

      propertyId: propertyId,

      url: Uri.parse('https://$host/v1_1/demo/auto/upload'),

      method: method,

      headers: headers,

      fields:
          fields ??
          const {
            'api_key': '123456789012345',

            'timestamp': '173719931',

            'signature': 'test-signature',

            'public_id': 'properties/test/upload',

            'type': 'authenticated',
          },

      contentLength: contentLength,

      expiresIn: 300,
    );
  }

  MediaUploadService createService({
    bool enabled = true,
    bool failStorage = false,
    bool failCompletion = false,
    bool mismatchedSession = false,
    bool mismatchedAuthorization = false,
    void Function(http.Request)? onApiRequest,
    void Function(http.Request)? onStorageRequest,
  }) {
    final apiClient = MockClient((request) async {
      onApiRequest?.call(request);

      final path = request.url.path;

      if (path.endsWith('/config')) {
        return jsonResponse({
          'success': true,

          'uploadEnabled': enabled,

          'limits': {},

          'maximumPropertyBytes': 534773760,

          'maximumPendingUploads': 5,

          'uploadSessionSeconds': 900,

          'uploadUrlSeconds': 300,
        });
      }

      if (path.endsWith('/sessions')) {
        return jsonResponse({
          'success': true,

          'session': {
            'sessionId': sessionId,

            'mediaId': mediaId,

            'propertyId': mismatchedSession ? 'other-property' : propertyId,

            'mediaType': 'image',

            'objectKey': 'properties/test/upload.jpg',

            'contentType': 'image/jpeg',

            'fileSize': 5,

            'expiresAt': DateTime.now()
                .add(const Duration(minutes: 15))
                .toIso8601String(),
          },
        }, status: 201);
      }

      if (path.endsWith('/upload-url')) {
        return jsonResponse({
          'success': true,

          'sessionId': sessionId,

          'mediaId': mismatchedAuthorization ? 'other-media' : mediaId,

          'propertyId': propertyId,

          'upload': {
            'url': 'https://$storageHost/v1_1/demo/auto/upload',

            'method': 'POST',

            'headers': {},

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
      }

      if (path.endsWith('/complete')) {
        if (failCompletion) {
          return jsonResponse({
            'success': false,

            'code': 'INVALID_IMAGE',

            'message': 'Image verification failed.',
          }, status: 422);
        }

        return jsonResponse({
          'success': true,

          'media': {
            'sessionId': sessionId,

            'mediaId': mediaId,

            'propertyId': propertyId,

            'status': 'ready',

            'fileSize': 4,

            'width': 800,

            'height': 600,

            'contentType': 'image/webp',
          },
        });
      }

      return jsonResponse({'success': false}, status: 404);
    });

    final storageClient = MockClient((request) async {
      onStorageRequest?.call(request);

      return http.Response('', failStorage ? 403 : 200);
    });

    addTearDown(apiClient.close);

    addTearDown(storageClient.close);

    final api = MediaApiService(
      client: apiClient,

      baseUrl: 'http://127.0.0.1:8787',

      tokenProvider: (_) async => 'test-firebase-token',
    );

    final storage = StorageUploadService(client: storageClient);

    final service = MediaUploadService(api: api, storage: storage);

    addTearDown(service.dispose);

    return service;
  }

  // ========================================
  // SUCCESSFUL UPLOAD
  // ========================================

  test('Completes full upload workflow', () async {
    final service = createService();

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result.isCompleted, isTrue);

    expect(result.percentage, 100);

    expect(result.sessionId, sessionId);

    expect(result.completion?.isReady, isTrue);
  });

  test('Reports all upload stages', () async {
    final stages = <MediaUploadStage>{};

    final service = createService();

    await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),

      onProgress: (progress) {
        stages.add(progress.stage);
      },
    );

    expect(
      stages,
      containsAll([
        MediaUploadStage.preparing,
        MediaUploadStage.reserving,
        MediaUploadStage.authorizing,
        MediaUploadStage.uploading,
        MediaUploadStage.verifying,
        MediaUploadStage.completed,
      ]),
    );
  });

  test('Uploads correct multipart content', () async {
    final media = createMedia();

    final service = createService(
      onStorageRequest: (request) {
        expect(request.method, 'POST');

        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data'),
        );

        expect(request.body, contains('name="public_id"'));

        expect(request.body, contains('name="signature"'));

        expect(containsBytes(request.bodyBytes, media.bytes), isTrue);
      },
    );

    final result = await service.uploadMedia(
      propertyId: propertyId,
      media: media,
    );

    expect(result.isCompleted, isTrue);
  });

  test('Never sends Firebase token to storage', () async {
    final service = createService(
      onStorageRequest: (request) {
        final headers = request.headers.keys.map((key) => key.toLowerCase());

        expect(headers, isNot(contains('authorization')));
      },
    );

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result.isCompleted, isTrue);
  });

  // ========================================
  // FAILURE HANDLING
  // ========================================

  test('Stops when uploads are disabled', () async {
    var storageRequests = 0;

    final service = createService(
      enabled: false,

      onStorageRequest: (_) {
        storageRequests++;
      },
    );

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result.isFailed, isTrue);

    expect(result.hasSession, isFalse);

    expect(storageRequests, 0);
  });

  test('Rejects modified prepared file', () async {
    var requests = 0;

    final service = createService(
      onApiRequest: (_) {
        requests++;
      },
    );

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(invalidChecksum: true),
    );

    expect(result.isFailed, isTrue);

    expect(requests, 0);
  });

  test('Handles storage upload failure', () async {
    final service = createService(failStorage: true);

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result.isFailed, isTrue);

    expect(result.hasSession, isTrue);

    expect(result.completion, isNull);
  });

  test('Handles backend verification failure', () async {
    final service = createService(failCompletion: true);

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result.isFailed, isTrue);

    expect(result.percentage, 100);

    expect(result.isCompleted, isFalse);
  });

  test('Rejects mismatched session', () async {
    final service = createService(mismatchedSession: true);

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result.isFailed, isTrue);
  });

  test('Rejects mismatched authorization', () async {
    var storageRequests = 0;

    final service = createService(
      mismatchedAuthorization: true,

      onStorageRequest: (_) {
        storageRequests++;
      },
    );

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),
    );

    expect(result.isFailed, isTrue);

    expect(storageRequests, 0);
  });

  // ========================================
  // STORAGE SECURITY
  // ========================================

  test('Shows an indeterminate indicator until upload progress is available', () {
    final media = createMedia();
    final upload = MediaUploadProgress.initial(media).copyWith(
      stage: MediaUploadStage.uploading,
    );
    expect(upload.displayProgress, isNull);
    expect(upload.copyWith(bytesSent: media.fileSize).displayProgress, 1);
  });

  test('Rejects untrusted storage host', () async {
    final client = MockClient((_) async {
      fail('Unexpected storage request.');
    });

    addTearDown(client.close);

    final storage = StorageUploadService(client: client);

    await expectLater(
      storage.upload(
        authorization: authorization(host: 'example.com'),

        bytes: createMedia().bytes,

        contentType: 'image/jpeg',
      ),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_STORAGE_URL',
        ),
      ),
    );
  });

  test('Rejects mismatched storage length', () async {
    final client = MockClient((_) async {
      fail('Unexpected storage request.');
    });

    addTearDown(client.close);

    final storage = StorageUploadService(client: client);

    await expectLater(
      storage.upload(
        authorization: authorization(contentLength: 10),

        bytes: createMedia().bytes,

        contentType: 'image/jpeg',
      ),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'FILE_SIZE_MISMATCH',
        ),
      ),
    );
  });

  test('Rejects unexpected upload fields', () async {
    final client = MockClient((_) async {
      fail('Unexpected storage request.');
    });

    addTearDown(client.close);

    final storage = StorageUploadService(client: client);

    await expectLater(
      storage.upload(
        authorization: authorization(
          fields: const {
            'api_key': '123456789012345',

            'timestamp': '173719931',

            'signature': 'test-signature',

            'public_id': 'properties/test/upload',

            'type': 'authenticated',

            'authorization': 'unexpected',
          },
        ),

        bytes: createMedia().bytes,

        contentType: 'image/jpeg',
      ),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_UPLOAD_FIELDS',
        ),
      ),
    );
  });

  test('Rejects non-POST upload method', () async {
    final client = MockClient((_) async {
      fail('Unexpected storage request.');
    });

    addTearDown(client.close);

    final storage = StorageUploadService(client: client);

    await expectLater(
      storage.upload(
        authorization: authorization(method: 'PUT'),

        bytes: createMedia().bytes,

        contentType: 'image/jpeg',
      ),

      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'INVALID_UPLOAD_METHOD',
        ),
      ),
    );
  });

  test('Reports cloud storage upload timeouts', () async {
    final client = MockClient((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      return http.Response('', 200);
    });

    addTearDown(client.close);

    final storage = StorageUploadService(client: client);

    await expectLater(
      storage.upload(
        authorization: authorization(),
        bytes: createMedia().bytes,
        contentType: 'image/jpeg',
        timeout: const Duration(milliseconds: 1),
      ),
      throwsA(
        isA<MediaApiException>().having(
          (error) => error.code,
          'code',
          'UPLOAD_TIMEOUT',
        ),
      ),
    );
  });

  // ========================================
  // CANCELLATION
  // ========================================

  test('Cancels before session creation', () async {
    var requests = 0;

    final cancellation = MediaUploadCancellation();

    cancellation.cancel();

    final service = createService(
      onApiRequest: (_) {
        requests++;
      },
    );

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),

      cancellation: cancellation,
    );

    expect(result.isCancelled, isTrue);

    expect(requests, 0);
  });

  test('Cancellation during transfer still verifies', () async {
    final cancellation = MediaUploadCancellation();

    final service = createService(
      onStorageRequest: (_) {
        cancellation.cancel();
      },
    );

    final result = await service.uploadMedia(
      propertyId: propertyId,

      media: createMedia(),

      cancellation: cancellation,
    );

    expect(result.isCompleted, isTrue);
  });

  // ========================================
  // BATCH UPLOADS
  // ========================================

  test('Uploads multiple media sequentially', () async {
    final service = createService();

    final result = await service.uploadBatch(
      propertyId: propertyId,

      items: [
        createMedia(id: 'first'),

        createMedia(id: 'second'),

        createMedia(id: 'third'),
      ],
    );

    expect(result.totalItems, 3);

    expect(result.completedItems, 3);

    expect(result.allCompleted, isTrue);

    expect(result.overallProgress, 1);
  });

  test('Stops batch after first failure', () async {
    final service = createService(failStorage: true);

    final result = await service.uploadBatch(
      propertyId: propertyId,

      items: [
        createMedia(id: 'first'),

        createMedia(id: 'second'),

        createMedia(id: 'third'),
      ],
    );

    expect(result.failedItems, 1);

    expect(result.cancelledItems, 2);

    expect(result.completedItems, 0);
  });

  test('Rejects oversized upload batch', () async {
    final service = createService();

    await expectLater(
      service.uploadBatch(
        propertyId: propertyId,

        items: List.generate(6, (index) => createMedia(id: 'item-$index')),
      ),

      throwsA(isA<MediaApiException>()),
    );
  });

  test('Rejects duplicate batch IDs', () async {
    final service = createService();

    await expectLater(
      service.uploadBatch(
        propertyId: propertyId,

        items: [
          createMedia(id: 'duplicate'),

          createMedia(id: 'duplicate'),
        ],
      ),

      throwsA(isA<MediaApiException>()),
    );
  });

  test('Reports batch progress', () async {
    final service = createService();

    var updates = 0;

    final result = await service.uploadBatch(
      propertyId: propertyId,

      items: [
        createMedia(id: 'first'),

        createMedia(id: 'second'),
      ],

      onProgress: (_) {
        updates++;
      },
    );

    expect(updates, greaterThan(2));

    expect(result.completedItems, 2);
  });

  test('Resets busy state after upload', () async {
    final service = createService();

    await service.uploadMedia(propertyId: propertyId, media: createMedia());

    expect(service.isBusy, isFalse);
  });
}
