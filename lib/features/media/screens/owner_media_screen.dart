import 'package:material_ui/material_ui.dart';

import '../../../models/app_user.dart';
import '../../../models/room.dart';
import '../../../repositories/owner_repository.dart';
import '../../maps/services/location_verification_api.dart';

import '../models/media_api_models.dart';
import '../models/media_api_exception.dart';
import '../models/media_batch_result.dart';
import '../models/prepared_media.dart';
import '../models/property_media.dart';
import '../models/property_media_collection.dart';
import '../models/property_media_filter.dart';

import '../repositories/property_media_repository.dart';

import '../services/media_api_service.dart';
import '../services/media_picker_service.dart';
import '../services/media_upload_service.dart';

import '../widgets/prepared_media_card.dart';
import '../widgets/media_batch_upload_panel.dart';
import '../widgets/property_media_statistics.dart';
import '../widgets/property_media_status_badge.dart';
import '../widgets/owner_video_preparation_panel.dart';
import '../widgets/owner_panorama_panel.dart';
import '../widgets/secure_media_image.dart';
import 'fullscreen_photo_viewer.dart';
import 'fullscreen_video_screen.dart';
import 'fullscreen_panorama_screen.dart';

class OwnerMediaScreen extends StatefulWidget {
  final AppUser user;
  final Room room;

  // Only the listing form supplies the ID returned by saveProperty.
  final String? savedPropertyId;
  final VoidCallback? onFinishListing;
  final VoidCallback? onPrevious;
  final bool active;

  const OwnerMediaScreen({
    super.key,
    required this.user,
    required this.room,
    this.savedPropertyId,
    this.onFinishListing,
    this.onPrevious,
    this.active = true,
  });

  @override
  State<OwnerMediaScreen> createState() => _OwnerMediaScreenState();
}

class _OwnerMediaScreenState extends State<OwnerMediaScreen> {
  String get _propertyId => widget.savedPropertyId ?? widget.room.id;
  bool get _listingFlow => widget.onFinishListing != null;
  final _videoPanelKey = GlobalKey<OwnerVideoPreparationPanelState>();
  bool _videoBusy = false;
  bool _finalizing = false;
  bool _videoPrepared = false;
  bool _acting = false;
  bool _finishing = false;
  bool _publishing = false;

  bool get _busy =>
      _uploading || _picking || _videoBusy || _acting || _publishing;
  Widget _buildVideoManagement(PropertyMediaCollection collection) {
    final existingVideoCount = collection.videos
        .where(
          (media) =>
              media.isReady ||
              media.isPending ||
              media.isProcessing ||
              media.isDeleting,
        )
        .length;

    return OwnerVideoPreparationPanel(
      key: _videoPanelKey,
      propertyId: _propertyId,
      existingVideoCount: existingVideoCount,
      maximumVideos: 2,
      enabled: _canPrepare,
      interactionLocked: _uploading || _picking || _acting,
      uploadEnabled: _config?.uploadEnabled == true &&
          _config?.videoEnabled == true,
      uploadDisabledReason: _quotaError ??
          (_config?.uploadEnabled == true
              ? _config?.videoDisabledReason
              : _config?.uploadDisabledReason),
      onStateChanged: (busy, prepared) {
        if (!mounted || (_videoBusy == busy && _videoPrepared == prepared)) {
          return;
        }
        final completedOperation = _videoBusy && !busy;
        setState(() {
          _videoBusy = busy;
          _videoPrepared = prepared;
        });
        if (completedOperation) _loadQuota();
      },
    );
  }

  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _champagne = Color(0xFFE8D5AE);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  static const Color _danger = Color(0xFFE57373);

  static const Color _success = Color(0xFF55C995);

  final _repository = PropertyMediaRepository();

  final _api = MediaApiService();

  final _picker = MediaPickerService();

  final _uploader = MediaUploadService();

  final _ownerRepository = OwnerRepository();

  final _locationApi = LocationVerificationApi();

  final _searchController = TextEditingController();

  final List<PreparedMedia> _prepared = [];

  late Stream<List<PropertyMedia>> _mediaStream;

  PropertyMediaQuery _query = const PropertyMediaQuery();

  PropertyMediaQuota? _quota;

  MediaApiConfig? _config;

  MediaBatchResult? _batchResult;

  MediaUploadCancellation? _cancellation;

  bool _loadingQuota = true;

  bool _picking = false;

  bool _uploading = false;

  String? _quotaError;

  int _quotaRequest = 0;

  bool get _canAccess =>
      widget.user.role == UserRole.owner &&
      !widget.user.isSuspended &&
      widget.room.ownerId == widget.user.uid &&
      _propertyId.isNotEmpty &&
      (widget.room.id.isEmpty || widget.room.id == _propertyId);

  bool get _canPrepare =>
      _canAccess && widget.user.isVerified && !widget.room.isRestricted;

  static const bool _integrationReady = true;

  bool get _canUpload =>
      _integrationReady &&
      _canPrepare &&
      _config?.uploadEnabled == true &&
      !_busy &&
      _prepared.isNotEmpty;

  @override
  void initState() {
    super.initState();

    _mediaStream = _canAccess
        ? _repository.watchOwnerMedia(_propertyId)
        : Stream.value(const <PropertyMedia>[]);

    if (_canAccess) {
      _loadQuota();
    }
  }

  @override
  void dispose() {
    _cancellation?.cancel();

    _searchController.dispose();

    _api.dispose();

    _locationApi.dispose();

    if (!_uploading) {
      _uploader.dispose();
    }

    super.dispose();
  }

  // ========================================
  // LOAD STORAGE QUOTA
  // ========================================

  Future<void> _loadQuota() async {
    final request = ++_quotaRequest;

    setState(() {
      _loadingQuota = true;
      _quotaError = null;
      _config = null;
      _quota = null;
    });

    try {
      final config = await _api.getConfig();
      if (!mounted || request != _quotaRequest) return;
      setState(() => _config = config);

      final quota = await _api.getPropertyQuota(_propertyId);

      if (!mounted || request != _quotaRequest) {
        return;
      }

      setState(() {
        _config = config;
        _quota = quota;
      });
    } on MediaApiException catch (error) {
      if (!mounted || request != _quotaRequest) {
        return;
      }

      setState(() {
        _quotaError = error.code == 'API_NOT_CONFIGURED'
            ? 'Media uploads are not configured for this build.'
            : error.message;
      });
    } catch (_) {
      if (!mounted || request != _quotaRequest) {
        return;
      }

      setState(() {
        _quotaError = 'Unable to retrieve cloud storage information.';
      });
    } finally {
      if (mounted && request == _quotaRequest) {
        setState(() {
          _loadingQuota = false;
        });
      }
    }
  }

  // ========================================
  // NOTIFICATIONS
  // ========================================

  void _notify(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), backgroundColor: _forest),
      );
  }

  // ========================================
  // SELECT MEDIA
  // ========================================

  Future<void> _pickMedia({bool panorama = false, bool camera = false}) async {
    if (!_canPrepare || _busy) {
      return;
    }

    final remaining = 5 - _prepared.length;

    if (remaining <= 0) {
      _notify('A maximum of five files can be prepared.');
      return;
    }

    setState(() {
      _picking = true;
    });

    try {
      final result = camera
          ? await _picker.capturePhotograph()
          : panorama
          ? await _picker.pickPanoramas(maximumItems: remaining)
          : await _picker.pickPhotographs(maximumItems: remaining);

      if (!mounted) return;

      final checksums = _prepared.map((item) => item.checksum).toSet();

      var duplicates = 0;

      setState(() {
        for (final item in result.items) {
          if (_prepared.length >= 5) {
            break;
          }

          if (!checksums.add(item.checksum)) {
            duplicates++;
            continue;
          }

          _prepared.add(item);
        }
      });

      if (result.hasFailures) {
        final messages = result.failures
            .map((failure) => '${failure.fileName}: ${failure.message}')
            .join('\n');

        await _showMessage(
          title: 'Some files could not be prepared',
          message: messages,
        );
      }

      if (duplicates > 0) {
        _notify('$duplicates duplicate file(s) skipped.');
      }
    } catch (_) {
      _notify('Unable to select media. Please try again.');
    } finally {
      if (mounted) {
        setState(() {
          _picking = false;
        });
      }
    }
  }

  Future<void> _showMessage({required String title, required String message}) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _forest,
        title: Text(title, style: const TextStyle(color: _ivory)),
        content: SingleChildScrollView(
          child: Text(message, style: const TextStyle(color: _sage)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close', style: TextStyle(color: _gold)),
          ),
        ],
      ),
    );
  }

  // ========================================
  // EDIT PREPARED CAPTION
  // ========================================

  Future<void> _editCaption(PreparedMedia media) async {
    if (_busy) return;

    var caption = media.caption;

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _forest,
        title: const Text('Edit caption', style: TextStyle(color: _ivory)),
        content: TextFormField(
          initialValue: media.caption,
          maxLength: 500,
          maxLines: 4,
          onChanged: (value) {
            caption = value;
          },
          style: const TextStyle(color: _ivory),
          decoration: const InputDecoration(
            hintText: 'Describe this property photograph...',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, caption.trim()),
            child: const Text('Save caption', style: TextStyle(color: _gold)),
          ),
        ],
      ),
    );

    if (!mounted || result == null) return;

    final index = _prepared.indexWhere((item) => item.id == media.id);

    if (index < 0) return;

    setState(() {
      _prepared[index] = _prepared[index].copyWith(caption: result);
    });
  }

  void _removePrepared(String id) {
    if (_busy) return;

    setState(() {
      _prepared.removeWhere((item) => item.id == id);
    });
  }

  // ========================================
  // UPLOAD PREPARED MEDIA
  // ========================================

  Future<bool> _uploadPrepared() async {
    if (!_canUpload) return false;

    final items = List<PreparedMedia>.of(_prepared);

    final cancellation = MediaUploadCancellation();

    setState(() {
      _uploading = true;
      _cancellation = cancellation;
      _batchResult = null;
    });

    try {
      final result = await _uploader.uploadBatch(
        propertyId: _propertyId,
        items: items,
        cancellation: cancellation,
        onProgress: (progress) {
          if (!mounted) return;

          setState(() {
            _batchResult = progress;
          });
        },
      );

      if (!mounted) return false;

      final attemptedIds = result.items
          .where((item) => item.isCompleted || item.hasSession)
          .map((item) => item.media.id)
          .toSet();

      setState(() {
        _batchResult = result;

        // Remove attempted items to prevent
        // accidental duplicate reservations.
        // Unattempted cancelled items remain.
        _prepared.removeWhere((item) => attemptedIds.contains(item.id));
      });

      _notify(result.summary);
      return result.allCompleted && result.totalItems == items.length;
    } catch (_) {
      if (!mounted) return false;

      // The server may have accepted a request
      // before a network failure occurred.
      // Do not automatically retry these files.

      setState(() {
        _prepared.clear();
      });

      _notify(
        'Upload interrupted. Review the media library '
        'before selecting these files again.',
      );
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _cancellation = null;
        });

        await _loadQuota();
      } else {
        _uploader.dispose();
      }
    }
  }

  // ========================================
  // SCREEN
  // ========================================

  @override
  Widget build(BuildContext context) {
    if (!_canAccess) {
      return Scaffold(
        backgroundColor: _midnight,
        appBar: AppBar(
          backgroundColor: _midnight,
          foregroundColor: _ivory,
          title: const Text('Property media'),
          actions: [
            if (_listingFlow)
              TextButton(
                onPressed: widget.onPrevious,
                child: const Text('Previous'),
              ),
          ],
        ),
        body: const Center(
          child: Text(
            'You do not have access to this property.',
            style: TextStyle(color: _sage),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !widget.active || _finishing ||
          (!_listingFlow && !_busy && !_finalizing),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.active && _listingFlow &&
            !_busy && !_finalizing && !_finishing) {
          widget.onPrevious?.call();
        }
      },
      child: Scaffold(
        backgroundColor: _midnight,
        appBar: AppBar(
          backgroundColor: _midnight,
          foregroundColor: _ivory,
          elevation: 0,
          automaticallyImplyLeading: !_busy,
          title: Text(
            _listingFlow ? 'Step 5 · Property media' : 'Property media',
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh storage information',
              onPressed: _loadingQuota || _busy ? null : _loadQuota,
              icon: const Icon(Icons.refresh, color: _gold),
            ),
          ],
        ),
        bottomNavigationBar: _listingFlow
            ? SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy || _finishing || _finalizing
                            ? null
                            : () => _completeWithUploads(
                                publish: !widget.room.isPublished,
                              ),
                        icon: _publishing
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: _midnight,
                                ),
                              )
                            : Icon(
                                widget.room.isPublished
                                    ? Icons.check_circle_outline
                                    : Icons.public_rounded,
                              ),
                        label: Text(
                          _finalizing || _publishing
                              ? 'Saving...'
                              : widget.room.isPublished
                              ? 'Save & close'
                              : 'Save & publish',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: _gold,
                          foregroundColor: _midnight,
                          minimumSize: const Size.fromHeight(48),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _busy || _finishing || _finalizing
                                  ? null : widget.onPrevious,
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('Previous'),
                            ),
                          ),
                          if (!widget.room.isPublished) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _busy || _finishing || _finalizing
                                    ? null
                                    : () => _completeWithUploads(publish: false),
                                icon: const Icon(Icons.save_outlined),
                                label: const Text('Save draft'),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (!widget.room.isPublished) ...[
                        const SizedBox(height: 8),
                        const Text(
                          'Your listing stays a draft until you publish.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: _sage, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                ),
              )
            : null,
        body: AbsorbPointer(
          absorbing: _finalizing && !_uploading && !_videoBusy,
          child: SafeArea(
          child: StreamBuilder<List<PropertyMedia>>(
            stream: _mediaStream,
            builder: (context, snapshot) {
              final collection = PropertyMediaCollection(
                items: snapshot.data ?? const <PropertyMedia>[],
              );

              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildHeader(),

                        const SizedBox(height: 24),

                        if (!_canPrepare)
                          _buildNotice(
                            icon: Icons.lock_outline,
                            message:
                                'A verified owner account '
                                'and unrestricted property '
                                'are required to add media.',
                          ),

                        if (!_loadingQuota &&
                            (!_integrationReady ||
                                _config?.uploadEnabled != true))
                          _buildNotice(
                            icon: Icons.info_outline,
                            message:
                                '${_quotaError ?? _config?.uploadDisabledReason ?? 'Cloud uploads are currently disabled.'} '
                                'You can still prepare photographs for preview.',
                          ),

                        const SizedBox(height: 20),

                        if (snapshot.hasError)
                          _buildNotice(
                            icon: Icons.error_outline,
                            message: 'Unable to load the media library.',
                          )
                        else if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            !snapshot.hasData)
                          const Center(
                            child: CircularProgressIndicator(color: _gold),
                          )
                        else
                          PropertyMediaStatistics(collection: collection),

                        const SizedBox(height: 20),

                        _buildQuota(),

                        const SizedBox(height: 24),

                        _buildCover(collection),

                        const SizedBox(height: 24),

                        _buildAddMedia(),

                        const SizedBox(height: 24),

                        _buildVideoManagement(collection),

                        const SizedBox(height: 24),

                        OwnerPanoramaPanel(
                          key: ValueKey('owner-panorama-$_propertyId'),
                          panoramas: collection.panoramas,
                          maximumPanoramas: 8,
                          enabled: _canPrepare && !_busy,
                          onAddPanorama: _prepared.length < 5
                              ? () => _pickMedia(panorama: true)
                              : null,
                        ),

                        if (_prepared.isNotEmpty) ...[
                          const SizedBox(height: 24),
                          _buildPreparedMedia(),
                        ],

                        if (_batchResult != null) ...[
                          const SizedBox(height: 24),
                          MediaBatchUploadPanel(
                            result: _batchResult!,
                            isUploading: _uploading,
                            onCancel: () {
                              _cancellation?.cancel();

                              _notify('Remaining uploads will stop.');
                            },
                            onDone: () {
                              setState(() {
                                _batchResult = null;
                              });
                            },
                          ),
                        ],

                        const SizedBox(height: 32),

                        if (!snapshot.hasError && snapshot.hasData)
                          _buildLibrary(collection),

                        const SizedBox(height: 30),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        ),
      ),
    );
  }

  // ========================================
  // PREMIUM HEADER
  // ========================================

  Future<void> _completeWithUploads({required bool publish}) async {
    if (_busy || _finishing || _finalizing || !_canAccess) return;
    setState(() => _finalizing = true);
    try {
      if (_prepared.isNotEmpty || _videoPrepared) {
        if (_loadingQuota) {
          _notify('Checking cloud storage. Please wait a moment.');
          return;
        }
        if (_config?.uploadEnabled != true) {
          _notify(_quotaError ?? _config?.uploadDisabledReason ??
              'Cloud uploads are unavailable. Selected files are still here.');
          return;
        }
        if (_videoPrepared && _config?.videoEnabled != true) {
          _notify(_config?.videoDisabledReason ??
              'Video uploads are currently unavailable.');
          return;
        }
        if (_prepared.isNotEmpty && !await _uploadPrepared()) {
          if (mounted) {
            _notify('Some media was not uploaded. Review the upload summary and media library.');
          }
          return;
        }
        if (!mounted) return;
        if (_videoPrepared) {
          // Let the video panel receive the refreshed upload/lock state after
          // the photograph batch before asking it to start.
          await WidgetsBinding.instance.endOfFrame;
          if (!mounted) return;
          final panel = _videoPanelKey.currentState;
          if (panel == null || !await panel.uploadPrepared()) {
            if (mounted) {
              _notify('Some videos were not uploaded. Review the video panel and media library.');
            }
            return;
          }
        }
      }
      if (!mounted) return;
      if (publish) {
        await _publishListing();
      } else {
        await _finishListing();
      }
    } finally {
      if (mounted) setState(() => _finalizing = false);
    }
  }

  bool get _hasUnfinishedMedia =>
      _prepared.isNotEmpty ||
      _videoPrepared ||
      (_batchResult?.hasFailures ?? false) ||
      (_videoPanelKey.currentState?.hasFailedUploads ?? false);

  Future<void> _finishListing() async {
    if (_busy || _finishing) return;
    if (_hasUnfinishedMedia) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Close without uploading selected files?'),
          content: const Text(
            'Your property and completed uploads are saved. '
            'Unuploaded or failed selections will not be included.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Continue editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true || _busy) return;
    }
    if (!mounted) return;
    setState(() => _finishing = true);
    widget.onFinishListing?.call();
  }

  Future<void> _publishListing() async {
    if (_busy || _finishing) return;

    if (_hasUnfinishedMedia) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _forest,
          title: const Text(
            'Publish without uploading selected files?',
            style: TextStyle(color: _ivory),
          ),
          content: const Text(
            'Your property details are saved. Unuploaded or failed files will '
            'not be included in the published listing.',
            style: TextStyle(color: _sage),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep editing'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Publish anyway',
                style: TextStyle(color: _gold),
              ),
            ),
          ],
        ),
      );

      if (!mounted || proceed != true || _busy) return;
    }

    setState(() => _publishing = true);

    try {
      final verification = await _locationApi.getStatus(_propertyId);

      if (!mounted) return;

      if (!verification.verificationEnabled) {
        _notify(
          'Location verification is currently unavailable. '
          'The listing remains a draft.',
        );
        return;
      }

      if (!verification.isVerified) {
        _notify('Verify your property location before publishing.');
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _forest,
          title: const Text(
            'Save & publish listing?',
            style: TextStyle(color: _ivory),
          ),
          content: Text(
            '"${widget.room.title}" will become visible to renters.',
            style: const TextStyle(color: _sage),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text(
                'Save & publish',
                style: TextStyle(color: _gold),
              ),
            ),
          ],
        ),
      );

      if (!mounted || confirmed != true) return;

      await _ownerRepository.setPublished(_propertyId, true);

      if (!mounted) return;

      _notify('Listing published.');
      setState(() {
        _publishing = false;
        _finishing = true;
      });
      widget.onFinishListing?.call();
    } on LocationVerificationException catch (error) {
      if (mounted) _notify(error.message);
    } on StateError catch (error) {
      if (mounted) _notify(error.message);
    } catch (_) {
      if (mounted) {
        _notify('Unable to publish the listing. Please try again.');
      }
    } finally {
      if (mounted && !_finishing) {
        setState(() => _publishing = false);
      }
    }
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_listingFlow) ...[
          _buildNotice(
            icon: Icons.check_circle_outline,
            message:
                'Listing details saved. Add or manage media below, '
                'then select Save & publish when the listing is ready.',
          ),
          const SizedBox(height: 20),
        ],
        const Text(
          'VRENT • PARTNER COLLECTION',
          style: TextStyle(
            color: _gold,
            fontSize: 11,
            letterSpacing: 2,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Your digital showcase.',
          style: TextStyle(
            color: _ivory,
            fontSize: 32,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          widget.room.title,
          style: const TextStyle(color: _champagne, fontSize: 17),
        ),
        const SizedBox(height: 6),
        Text(
          widget.room.location,
          style: const TextStyle(color: _sage, fontSize: 13),
        ),
        const SizedBox(height: 14),
        const Text(
          'Manage photographs, walkthroughs and '
          'immersive virtual tours for your property.',
          style: TextStyle(color: _sage, fontSize: 14, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildNotice({required IconData icon, required String message}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _gold.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: _gold, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: _champagne,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // STORAGE QUOTA
  // ========================================

  Widget _buildQuota() {
    final quota = _quota;

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Cloud storage', Icons.cloud_outlined),

          const SizedBox(height: 18),

          if (_loadingQuota)
            const LinearProgressIndicator(
              color: _gold,
              backgroundColor: _border,
            )
          else if (_quotaError != null || quota == null) ...[
            Text(
              _quotaError ?? 'Storage information unavailable.',
              style: const TextStyle(color: _sage, fontSize: 13),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _loadQuota,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ] else ...[
            Text(
              PropertyMediaCollection.formatBytes(quota.usedBytes),
              style: const TextStyle(
                color: _ivory,
                fontSize: 28,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 6),

            Text(
              'of ${PropertyMediaCollection.formatBytes(quota.maximumBytes)} reserved storage',
              style: const TextStyle(color: _sage, fontSize: 12),
            ),

            const SizedBox(height: 14),

            _progressBar(quota.storageUsage),

            const SizedBox(height: 12),

            Text(
              '${PropertyMediaCollection.formatBytes(quota.remainingBytes)} remaining',
              style: const TextStyle(color: _gold, fontSize: 12),
            ),

            const SizedBox(height: 24),

            _quotaRow('Photographs', quota.images),

            const SizedBox(height: 18),

            _quotaRow('Video walkthroughs', quota.videos),

            const SizedBox(height: 18),

            _quotaRow('360° virtual tours', quota.panoramas),

            const SizedBox(height: 18),

            Text(
              '${quota.pendingUploads} pending uploads',
              style: const TextStyle(color: _sage, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _quotaRow(String title, MediaItemQuota quota) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(color: _ivory, fontSize: 13),
              ),
            ),
            Text(
              '${quota.used}/${quota.maximum}',
              style: const TextStyle(color: _gold, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _progressBar(quota.usagePercentage),
      ],
    );
  }

  Widget _progressBar(double value) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 6,
        backgroundColor: _border,
        valueColor: const AlwaysStoppedAnimation<Color>(_gold),
      ),
    );
  }

  // ========================================
  // COVER PHOTOGRAPH
  // ========================================

  Widget _buildCover(PropertyMediaCollection collection) {
    final cover = collection.coverPhotograph;

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Cover photograph', Icons.star_outline),
          const SizedBox(height: 16),
          Container(
            height: 180,
            width: double.infinity,
            decoration: BoxDecoration(
              color: _midnight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _border),
            ),
            clipBehavior: Clip.antiAlias,
            child: cover != null
                ? SecureMediaImage(media: cover, api: _api)
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.image_outlined, color: _gold, size: 42),
                      const SizedBox(height: 12),
                      Text(
                        'No cover photograph yet',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: _ivory, fontSize: 14),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'Add photographs to showcase your property.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _sage, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Your cover photograph creates the first '
            'impression renters see.',
            style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  // ========================================
  // ADD MEDIA
  // ========================================

  Widget _buildAddMedia() {
    final enabled = _canPrepare && !_busy && _prepared.length < 5;

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(
            'Add property media',
            Icons.add_photo_alternate_outlined,
          ),
          const SizedBox(height: 10),
          const Text(
            'Prepare up to five files at a time.',
            style: TextStyle(color: _sage, fontSize: 13),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 650 ? 4 : 2;

              return GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: 130,
                children: [
                  _mediaAction(
                    icon: Icons.photo_library_outlined,
                    title: 'Gallery',
                    subtitle: 'Select photos',
                    onTap: enabled ? () => _pickMedia() : null,
                  ),
                  _mediaAction(
                    icon: Icons.camera_alt_outlined,
                    title: 'Camera',
                    subtitle: 'Capture photo',
                    onTap: enabled ? () => _pickMedia(camera: true) : null,
                  ),
                  _mediaAction(
                    icon: Icons.panorama_outlined,
                    title: '360° Tour',
                    subtitle: 'Select panorama',
                    onTap: enabled ? () => _pickMedia(panorama: true) : null,
                  ),
                ],
              );
            },
          ),
          if (_picking) ...[
            const SizedBox(height: 18),
            const LinearProgressIndicator(
              color: _gold,
              backgroundColor: _border,
            ),
            const SizedBox(height: 8),
            const Text(
              'Preparing selected files...',
              style: TextStyle(color: _sage, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _mediaAction({
    required IconData icon,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
  }) {
    final enabled = onTap != null;

    return Material(
      color: _midnight,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: enabled ? _gold : _sage, size: 28),
              const SizedBox(height: 10),
              Text(
                title,
                style: TextStyle(
                  color: enabled ? _ivory : _sage,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _sage, fontSize: 10),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================
  // PREPARED MEDIA
  // ========================================

  Widget _buildPreparedMedia() {
    final totalBytes = _prepared.fold<int>(
      0,
      (total, item) => total + item.fileSize,
    );

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Prepared media', Icons.collections_outlined),

          const SizedBox(height: 10),

          Text(
            '${_prepared.length}/5 files • '
            '${PropertyMediaCollection.formatBytes(totalBytes)}',
            style: const TextStyle(color: _sage, fontSize: 13),
          ),

          const SizedBox(height: 18),

          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 800
                  ? 3
                  : constraints.maxWidth >= 480
                  ? 2
                  : 1;

              final width =
                  (constraints.maxWidth - ((columns - 1) * 12)) / columns;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final media in _prepared)
                    SizedBox(
                      width: width,
                      child: PreparedMediaCard(
                        media: media,
                        onRemove: _busy
                            ? null
                            : () => _removePrepared(media.id),
                        onEditCaption: _busy ? null : () => _editCaption(media),
                      ),
                    ),
                ],
              );
            },
          ),

          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _canUpload ? _uploadPrepared : null,
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text(
                _uploading
                    ? 'Uploading...'
                    : _integrationReady
                    ? 'Upload ${_prepared.length} files'
                    : 'Cloud uploads unavailable',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _midnight,
                disabledBackgroundColor: _border,
                disabledForegroundColor: _sage,
                padding: const EdgeInsets.symmetric(vertical: 17),
              ),
            ),
          ),

          const SizedBox(height: 10),

          Center(
            child: TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      setState(() {
                        _prepared.clear();
                      });
                    },
              child: const Text(
                'Clear selection',
                style: TextStyle(color: _danger),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // MEDIA LIBRARY
  // ========================================

  Widget _buildLibrary(PropertyMediaCollection collection) {
    final items = _query.apply(collection.items);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Media library', Icons.photo_library_outlined),

        const SizedBox(height: 8),

        Text(
          '${collection.visibleItems.length} media items',
          style: const TextStyle(color: _sage, fontSize: 13),
        ),

        const SizedBox(height: 18),

        TextField(
          controller: _searchController,
          style: const TextStyle(color: _ivory),
          onChanged: (value) {
            setState(() {
              _query = _query.copyWith(search: value);
            });
          },
          decoration: InputDecoration(
            hintText: 'Search media...',
            hintStyle: const TextStyle(color: _sage),
            prefixIcon: const Icon(Icons.search, color: _gold),
            filled: true,
            fillColor: _forest,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _border),
            ),
          ),
        ),

        const SizedBox(height: 14),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final filter in PropertyMediaFilter.values)
              ChoiceChip(
                label: Text(filter.label),
                selected: _query.filter == filter,
                selectedColor: _gold,
                backgroundColor: _forest,
                labelStyle: TextStyle(
                  color: _query.filter == filter ? _midnight : _sage,
                  fontSize: 12,
                ),
                onSelected: (_) {
                  setState(() {
                    _query = _query.copyWith(filter: filter);
                  });
                },
              ),
          ],
        ),

        const SizedBox(height: 16),

        Row(
          children: [
            Expanded(
              child: Text(
                '${items.length} results',
                style: const TextStyle(color: _sage, fontSize: 12),
              ),
            ),
            DropdownButton<PropertyMediaSort>(
              value: _query.sort,
              dropdownColor: _forest,
              style: const TextStyle(color: _ivory, fontSize: 12),
              items: [
                for (final sort in PropertyMediaSort.values)
                  DropdownMenuItem(value: sort, child: Text(sort.label)),
              ],
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _query = _query.copyWith(sort: value);
                });
              },
            ),
          ],
        ),

        const SizedBox(height: 16),

        if (items.isEmpty)
          _buildEmptyLibrary(collection.visibleItems.isEmpty)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1000
                  ? 4
                  : constraints.maxWidth >= 700
                  ? 3
                  : constraints.maxWidth >= 400
                  ? 2
                  : 1;

              final width =
                  (constraints.maxWidth - ((columns - 1) * 12)) / columns;

              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final media in items)
                    SizedBox(
                      key: ValueKey(media.id),
                      width: width,
                      child: _buildMediaCard(media),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _buildEmptyLibrary(bool empty) {
    return _panel(
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 30),
          child: Column(
            children: [
              Icon(
                empty ? Icons.photo_library_outlined : Icons.search_off,
                color: _gold,
                size: 44,
              ),
              const SizedBox(height: 16),
              Text(
                empty ? 'Your showcase starts here.' : 'No matching media',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _ivory,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                empty
                    ? 'Your property media will appear '
                          'here after uploading.'
                    : 'Try another search or category.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _sage, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================
  // STORED MEDIA CARD
  // ========================================

  Widget _buildMediaCard(PropertyMedia media) {
    final icon = media.isVideo
        ? Icons.videocam_outlined
        : media.isPanorama
        ? Icons.panorama_outlined
        : Icons.image_outlined;

    return Container(
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Container(
              color: _midnight,
              child: Stack(
                children: [
                  if (media.isReady && !media.isVideo)
                    Positioned.fill(
                      child: SecureMediaImage(media: media, api: _api),
                    )
                  else
                    Center(child: Icon(icon, color: _gold, size: 42)),
                  if (media.isCover && media.isReady)
                    const Positioned(
                      top: 12,
                      right: 12,
                      child: Icon(Icons.star, color: _gold),
                    ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  media.fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _ivory,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  media.formattedFileSize,
                  style: const TextStyle(color: _sage, fontSize: 11),
                ),

                const SizedBox(height: 10),

                PropertyMediaStatusBadge(status: media.status),

                if (media.caption.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    media.caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _sage, fontSize: 12),
                  ),
                ],

                if (media.isFailed) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Upload requires review.',
                    style: TextStyle(color: _danger, fontSize: 11),
                  ),
                ],

                if (media.isReady) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'Verified media',
                    style: TextStyle(color: _success, fontSize: 11),
                  ),
                ],

                const SizedBox(height: 10),
                if (media.isReady)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _previewMedia(media),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('Preview'),
                    ),
                  ),
                if (_canPrepare && (media.isReady || media.isFailed))
                  Wrap(
                    spacing: 4,
                    children: [
                      if (media.canSetAsCover && !media.isCover)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _runMediaAction(
                                  () => _api.setCoverPhotograph(
                                    propertyId: _propertyId,
                                    mediaId: media.id,
                                  ),
                                  'Cover photograph updated.',
                                ),
                          child: const Text('Set cover'),
                        ),
                      if (media.isReady)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _editStoredCaption(media),
                          child: const Text('Caption'),
                        ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _deleteStoredMedia(media),
                        child: const Text(
                          'Remove',
                          style: TextStyle(color: _danger),
                        ),
                      ),
                    ],
                  ),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => _showMediaDetails(media),
                    child: const Text(
                      'View details',
                      style: TextStyle(color: _gold, fontSize: 11),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _previewMedia(PropertyMedia media) {
    if (!media.isReady || _busy) return;
    final Widget viewer = media.isVideo
        ? FullscreenVideoScreen(media: media, propertyTitle: widget.room.title)
        : media.isPanorama
        ? FullscreenPanoramaScreen(
            media: media,
            propertyTitle: widget.room.title,
          )
        : FullscreenPhotoViewer(
            photographs: [media],
            propertyTitle: widget.room.title,
          );
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => viewer));
  }

  Future<void> _runMediaAction(
    Future<Object?> Function() action,
    String success,
  ) async {
    if (!_canPrepare || _busy) return;
    setState(() => _acting = true);
    try {
      await action();
      _notify(success);
    } on MediaApiException catch (error) {
      _notify(error.message);
    } catch (_) {
      _notify('Unable to complete the media action. Please try again.');
    } finally {
      if (mounted) {
        setState(() => _acting = false);
        await _loadQuota();
      }
    }
  }

  Future<void> _editStoredCaption(PropertyMedia media) async {
    if (!_canPrepare || _busy || !media.isReady) return;
    var caption = media.caption;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit caption'),
        content: TextFormField(
          initialValue: media.caption,
          maxLength: 500,
          maxLines: 4,
          onChanged: (value) => caption = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, caption.trim()),
            child: const Text('Save caption'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    await _runMediaAction(
      () => _api.updateMediaCaption(
        propertyId: _propertyId,
        mediaId: media.id,
        caption: result,
      ),
      'Caption updated.',
    );
  }

  Future<void> _deleteStoredMedia(PropertyMedia media) async {
    if (!_canPrepare || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove media?'),
        content: Text(
          'Remove ${media.fileName} from this property? '
          'The server must accept the deletion request.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove', style: TextStyle(color: _danger)),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _runMediaAction(
      () => _api.deleteMedia(propertyId: _propertyId, mediaId: media.id),
      'Deletion request accepted.',
    );
  }

  Future<void> _showMediaDetails(PropertyMedia media) {
    return _showMessage(
      title: media.fileName,
      message:
          'Type: ${media.type.label}\n\n'
          'Status: ${media.status.label}\n\n'
          'Size: ${media.formattedFileSize}\n\n'
          'Dimensions: ${media.width} × ${media.height}\n\n'
          'Caption: ${media.caption.isEmpty ? 'None' : media.caption}',
    );
  }

  // ========================================
  // SHARED UI
  // ========================================

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: _gold, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: _ivory,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
