import 'package:crypto/crypto.dart';

import '../../../core/media/media_config.dart';

import '../models/media_api_exception.dart';
import '../models/media_api_models.dart';
import '../models/media_batch_result.dart';
import '../models/media_upload_progress.dart';
import '../models/prepared_media.dart';

import 'media_api_service.dart';
import 'storage_upload_service.dart';

typedef MediaProgressCallback = void Function(MediaUploadProgress progress);

typedef MediaBatchProgressCallback = void Function(MediaBatchResult result);

class MediaUploadCancellation {
  bool _cancelled = false;

  bool get isCancelled => _cancelled;

  void cancel() {
    _cancelled = true;
  }
}

class _UploadCancelled implements Exception {
  const _UploadCancelled();
}

class MediaUploadService {
  final MediaApiService _api;

  final StorageUploadService _storage;

  final bool _ownsApi;

  final bool _ownsStorage;

  bool _busy = false;

  MediaUploadService({MediaApiService? api, StorageUploadService? storage})
    : _api = api ?? MediaApiService(),
      _storage = storage ?? StorageUploadService(),
      _ownsApi = api == null,
      _ownsStorage = storage == null;

  bool get isBusy => _busy;

  // ========================================
  // CHECK CANCELLATION
  // ========================================

  void _checkCancellation(MediaUploadCancellation? cancellation) {
    if (cancellation?.isCancelled == true) {
      throw const _UploadCancelled();
    }
  }

  // ========================================
  // VALIDATE PREPARED MEDIA
  // ========================================

  void _validateMedia(PreparedMedia media) {
    if (media.bytes.isEmpty) {
      throw const MediaApiException(
        message: 'The selected file is empty.',
        code: 'EMPTY_FILE',
      );
    }

    final maximumBytes = media.isVideo
        ? 50 * 1024 * 1024
        : media.isPanorama
        ? 20 * 1024 * 1024
        : 10 * 1024 * 1024;

    if (media.fileSize > maximumBytes) {
      throw const MediaApiException(
        message: 'The file exceeds the upload size limit.',
        code: 'FILE_TOO_LARGE',
      );
    }

    if (media.caption.length > 500) {
      throw const MediaApiException(
        message: 'The caption must not exceed 500 characters.',
        code: 'CAPTION_TOO_LONG',
      );
    }

    final checksum = sha256.convert(media.bytes).toString();

    if (checksum != media.checksum) {
      throw const MediaApiException(
        message: 'The prepared file has changed. Select it again.',
        code: 'CHECKSUM_MISMATCH',
      );
    }
  }

  // ========================================
  // VALIDATE UPLOAD SESSION
  // ========================================

  void _validateSession({
    required MediaUploadSession session,
    required PreparedMedia media,
    required String propertyId,
  }) {
    if (session.propertyId != propertyId ||
        session.mediaType != media.type.name ||
        session.contentType != media.contentType ||
        session.fileSize != media.fileSize) {
      throw const MediaApiException(
        message: 'The upload session does not match the selected file.',
        code: 'SESSION_MISMATCH',
      );
    }

    if (session.isExpired) {
      throw const MediaApiException(
        message: 'The upload session has expired.',
        code: 'SESSION_EXPIRED',
        statusCode: 410,
      );
    }
  }

  // ========================================
  // VALIDATE SIGNED AUTHORIZATION
  // ========================================

  void _validateAuthorization({
    required MediaUploadSession session,
    required MediaUploadAuthorization authorization,
  }) {
    if (authorization.sessionId != session.sessionId ||
        authorization.mediaId != session.mediaId ||
        authorization.propertyId != session.propertyId ||
        authorization.contentLength != session.fileSize) {
      throw const MediaApiException(
        message: 'Upload authorization does not match the session.',
        code: 'AUTHORIZATION_MISMATCH',
      );
    }
  }

  // ========================================
  // UPLOAD ONE MEDIA ITEM
  // ========================================

  Future<MediaUploadProgress> _uploadOne({
    required String propertyId,
    required PreparedMedia media,
    MediaProgressCallback? onProgress,
    MediaUploadCancellation? cancellation,
  }) async {
    var progress = MediaUploadProgress.initial(media);

    void emit(MediaUploadProgress next) {
      progress = next;

      onProgress?.call(progress);
    }

    try {
      _checkCancellation(cancellation);

      emit(progress.copyWith(stage: MediaUploadStage.preparing));

      _validateMedia(media);

      final config = await _api.getConfig();

      if (!config.uploadEnabled) {
        throw const MediaApiException(
          message: 'Media uploads are temporarily unavailable.',
          code: 'UPLOAD_DISABLED',
          statusCode: 503,
        );
      }

      _checkCancellation(cancellation);

      // ====================================
      // RESERVE STORAGE
      // ====================================

      emit(progress.copyWith(stage: MediaUploadStage.reserving));

      final session = await _api.createSession(
        propertyId: propertyId,
        media: media,
      );

      emit(
        progress.copyWith(
          sessionId: session.sessionId,
          mediaId: session.mediaId,
        ),
      );

      _validateSession(session: session, media: media, propertyId: propertyId);

      _checkCancellation(cancellation);

      // ====================================
      // REQUEST SIGNED URL
      // ====================================

      emit(progress.copyWith(stage: MediaUploadStage.authorizing));

      final authorization = await _api.getUploadUrl(session.sessionId);

      _validateAuthorization(session: session, authorization: authorization);

      _checkCancellation(cancellation);

      // ====================================
      // UPLOAD TO CLOUDINARY
      // ====================================

      emit(progress.copyWith(stage: MediaUploadStage.uploading));

      await _storage.upload(
        authorization: authorization,

        bytes: media.bytes,

        contentType: media.contentType,

        timeout: media.isVideo
            ? MediaConfig.videoUploadTimeout
            : MediaConfig.imageUploadTimeout,

        onProgress: (sent, total) {
          emit(progress.copyWith(bytesSent: sent, totalBytes: total));
        },
      );

      // Once transfer succeeds, finish backend
      // verification even if cancellation was
      // requested during the transfer.

      // ====================================
      // BACKEND VERIFICATION
      // ====================================

      emit(
        progress.copyWith(
          stage: MediaUploadStage.verifying,
          bytesSent: media.fileSize,
        ),
      );

      final completion = await _api.completeUpload(session.sessionId);

      if (!completion.isReady ||
          completion.sessionId != session.sessionId ||
          completion.mediaId != session.mediaId ||
          completion.propertyId != propertyId) {
        throw const MediaApiException(
          message: 'The server could not confirm the finalized media.',
          code: 'COMPLETION_MISMATCH',
        );
      }

      // ====================================
      // COMPLETED
      // ====================================

      emit(
        progress.copyWith(
          stage: MediaUploadStage.completed,

          bytesSent: media.fileSize,

          completion: completion,
        ),
      );

      return progress;
    } on _UploadCancelled {
      emit(
        progress.copyWith(
          stage: MediaUploadStage.cancelled,

          errorMessage: progress.hasSession
              ? 'Upload cancelled. Reserved storage '
                    'will require session cleanup.'
              : 'Upload cancelled.',
        ),
      );

      if (progress.sessionId != null) {
        try {
          await _api.cancelUpload(progress.sessionId!);
        } catch (_) {
          // Expired-session recovery remains the fallback.
        }
      }

      return progress;
    } on MediaApiException catch (error) {
      emit(
        progress.copyWith(
          stage: MediaUploadStage.failed,

          errorMessage: error.message,
        ),
      );

      return progress;
    } catch (_) {
      emit(
        progress.copyWith(
          stage: MediaUploadStage.failed,

          errorMessage: 'An unexpected upload error occurred.',
        ),
      );

      return progress;
    }
  }

  // ========================================
  // PUBLIC SINGLE UPLOAD
  // ========================================

  Future<MediaUploadProgress> uploadMedia({
    required String propertyId,

    required PreparedMedia media,

    MediaProgressCallback? onProgress,

    MediaUploadCancellation? cancellation,
  }) async {
    if (_busy) {
      throw const MediaApiException(
        message: 'An upload is already running.',
        code: 'UPLOAD_BUSY',
      );
    }

    _busy = true;

    try {
      return await _uploadOne(
        propertyId: propertyId,

        media: media,

        onProgress: onProgress,

        cancellation: cancellation,
      );
    } finally {
      _busy = false;
    }
  }

  // ========================================
  // SEQUENTIAL BATCH UPLOAD
  // ========================================

  Future<MediaBatchResult> uploadBatch({
    required String propertyId,

    required List<PreparedMedia> items,

    MediaBatchProgressCallback? onProgress,

    MediaUploadCancellation? cancellation,
  }) async {
    if (_busy) {
      throw const MediaApiException(
        message: 'An upload is already running.',
        code: 'UPLOAD_BUSY',
      );
    }

    if (items.length > 5) {
      throw const MediaApiException(
        message: 'Upload a maximum of five files per batch.',
        code: 'BATCH_LIMIT_EXCEEDED',
      );
    }

    final ids = items.map((item) => item.id).toSet();

    if (ids.length != items.length) {
      throw const MediaApiException(
        message: 'The upload batch contains duplicate items.',
        code: 'DUPLICATE_MEDIA',
      );
    }

    _busy = true;

    final states = items.map(MediaUploadProgress.initial).toList();

    void emitBatch() {
      onProgress?.call(MediaBatchResult(items: states));
    }

    try {
      emitBatch();

      for (var index = 0; index < items.length; index++) {
        if (cancellation?.isCancelled == true) {
          states[index] = states[index].copyWith(
            stage: MediaUploadStage.cancelled,
            errorMessage: 'Batch upload cancelled.',
          );

          emitBatch();

          continue;
        }

        final result = await _uploadOne(
          propertyId: propertyId,

          media: items[index],

          cancellation: cancellation,

          onProgress: (progress) {
            states[index] = progress;

            emitBatch();
          },
        );

        states[index] = result;

        emitBatch();

        // Stop creating new reservations after
        // a failure until the owner can review it.

        if (result.isFailed) {
          for (
            var remaining = index + 1;
            remaining < states.length;
            remaining++
          ) {
            states[remaining] = states[remaining].copyWith(
              stage: MediaUploadStage.cancelled,
              errorMessage: 'Batch stopped after an upload failed.',
            );
          }

          emitBatch();

          break;
        }
      }

      return MediaBatchResult(items: states);
    } finally {
      _busy = false;
    }
  }

  // ========================================
  // CLEAN UP A FAILED RESERVATION
  // ========================================

  Future<void> cancelReservedSession(String sessionId) async {
    try {
      await _api.cancelUpload(sessionId);
    } catch (_) {
      // Expired or already-finalized sessions are handled by
      // the backend cleanup worker.
    }
  }

  // ========================================
  // DISPOSE SERVICES
  // ========================================

  void dispose() {
    if (_ownsApi) {
      _api.dispose();
    }

    if (_ownsStorage) {
      _storage.dispose();
    }
  }
}
