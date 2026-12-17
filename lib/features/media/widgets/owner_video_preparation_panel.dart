import 'package:material_ui/material_ui.dart';

import '../models/prepared_video.dart';
import '../models/prepared_media.dart';
import '../models/property_media.dart';
import '../services/owner_video_workflow_service.dart';
import '../services/media_upload_service.dart';
import '../models/media_batch_result.dart';
import '../models/media_upload_progress.dart';
import '../services/video_validation_service.dart';
import 'prepared_video_card.dart';

class OwnerVideoPreparationPanel extends StatefulWidget {
  final String propertyId;
  final int existingVideoCount;
  final int maximumVideos;
  final bool enabled;
  // Temporary UI lock, unlike enabled (which represents access).
  final bool interactionLocked;
  final bool uploadEnabled;
  final String? uploadDisabledReason;
  final void Function(bool busy, bool hasPrepared)? onStateChanged;

  const OwnerVideoPreparationPanel({
    super.key,
    required this.propertyId,
    required this.existingVideoCount,
    this.maximumVideos = 2,
    this.enabled = true,
    this.interactionLocked = false,
    this.uploadEnabled = true,
    this.uploadDisabledReason,
    this.onStateChanged,
  });

  @override
  OwnerVideoPreparationPanelState createState() =>
      OwnerVideoPreparationPanelState();
}

class OwnerVideoPreparationPanelState
    extends State<OwnerVideoPreparationPanel> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);
  static const Color _danger = Color(0xFFE57373);

  final OwnerVideoWorkflowService _workflow = OwnerVideoWorkflowService();
  final MediaUploadService _uploader = MediaUploadService();
  MediaUploadCancellation? _cancellation;
  MediaBatchResult? _uploadResult;

  final List<PreparedVideo> _prepared = [];

  bool _busy = false;
  bool _uploading = false;
  String? _error;
  VideoWorkflowStage _workflowStage = VideoWorkflowStage.selecting;
  double _workflowProgress = 0;

  int _requestId = 0;

  bool get hasFailedUploads => _uploadResult?.hasFailures ?? false;

  int get _usedSlots => widget.existingVideoCount + _prepared.length;

  int get _remainingSlots => (widget.maximumVideos - _usedSlots)
      .clamp(0, widget.maximumVideos)
      .toInt();

  bool get _canInteract =>
      widget.enabled && !widget.interactionLocked && !_busy && !_uploading;
  bool get _canPrepare => _canInteract && _remainingSlots > 0;

  void _reportState() {
    widget.onStateChanged?.call(_busy || _uploading, _prepared.isNotEmpty);
  }

  int get _totalBytes =>
      _prepared.fold<int>(0, (total, video) => total + video.fileSize);

  String get _formattedTotalSize =>
      '${(_totalBytes / (1024 * 1024)).toStringAsFixed(2)} MiB';

  @override
  void didUpdateWidget(covariant OwnerVideoPreparationPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.propertyId != widget.propertyId || !widget.enabled) {
      _requestId++;
      _prepared.clear();
      _error = null;
    }
  }

  Future<void> _selectVideo({required bool camera}) async {
    if (!_canPrepare) {
      return;
    }

    final requestId = ++_requestId;
    final propertyId = widget.propertyId;

    setState(() {
      _busy = true;
      _error = null;
      _workflowStage = VideoWorkflowStage.selecting;
      _workflowProgress = 0;
    });
    _reportState();

    try {
      final video = camera
          ? await _workflow.recordFromCamera(
              onProgress: (stage, progress) {
                if (mounted && requestId == _requestId) {
                  setState(() {
                    _workflowStage = stage;
                    _workflowProgress = progress.clamp(0.0, 1.0);
                  });
                }
              },
            )
          : await _workflow.selectFromGallery(
              onProgress: (stage, progress) {
                if (mounted && requestId == _requestId) {
                  setState(() {
                    _workflowStage = stage;
                    _workflowProgress = progress.clamp(0.0, 1.0);
                  });
                }
              },
            );

      if (!mounted ||
          requestId != _requestId ||
          propertyId != widget.propertyId ||
          !widget.enabled) {
        return;
      }

      if (video == null) {
        return;
      }

      final duplicate = _prepared.any(
        (item) => item.checksum == video.checksum,
      );

      if (duplicate) {
        setState(() {
          _error = 'This video has already been prepared.';
        });

        return;
      }

      if (_remainingSlots <= 0) {
        setState(() {
          _error = 'The property video allowance has been reached.';
        });

        return;
      }

      setState(() {
        _prepared.add(video);
      });
    } on VideoValidationException catch (error) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted && requestId == _requestId) {
        setState(() {
          _error =
              'Unable to prepare the selected video. '
              'Please try another MP4 file.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
        _reportState();
      }
    }
  }

  Future<void> _editCaption(PreparedVideo video) async {
    if (!_canInteract) {
      return;
    }

    final propertyId = widget.propertyId;

    final controller = TextEditingController(text: video.caption);

    String? caption;

    try {
      caption = await showDialog<String>(
        context: context,

        builder: (dialogContext) {
          return AlertDialog(
            backgroundColor: _forest,

            title: const Text(
              'Edit video caption',
              style: TextStyle(color: _ivory),
            ),

            content: TextField(
              controller: controller,
              maxLength: 500,
              minLines: 3,
              maxLines: 5,

              style: const TextStyle(color: _ivory),

              decoration: const InputDecoration(
                hintText:
                    'Describe what renters can see '
                    'in this walkthrough.',

                hintStyle: TextStyle(color: _sage),

                border: OutlineInputBorder(),
              ),
            ),

            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                },

                child: const Text('Cancel', style: TextStyle(color: _sage)),
              ),

              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _midnight,
                ),

                onPressed: () {
                  Navigator.of(dialogContext).pop(controller.text.trim());
                },

                child: const Text('Save caption'),
              ),
            ],
          );
        },
      );
    } finally {
      controller.dispose();
    }

    if (!mounted ||
        caption == null ||
        propertyId != widget.propertyId ||
        !_canInteract) {
      return;
    }

    final index = _prepared.indexWhere((item) => item.id == video.id);

    if (index < 0) {
      return;
    }

    try {
      final normalized = const VideoValidationService().validateCaption(
        caption,
      );

      setState(() {
        _prepared[index] = _prepared[index].copyWith(caption: normalized);

        _error = null;
      });
    } on VideoValidationException catch (error) {
      setState(() {
        _error = error.message;
      });
    }
  }

  void _removeVideo(PreparedVideo video) {
    if (!_canInteract) {
      return;
    }

    setState(() {
      _prepared.removeWhere((item) => item.id == video.id);

      _error = null;
    });
    _reportState();
  }

  Future<void> _clearPrepared() async {
    if (!_canInteract || _prepared.isEmpty) {
      return;
    }

    final propertyId = widget.propertyId;

    final confirmed = await showDialog<bool>(
      context: context,

      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _forest,

          title: const Text(
            'Clear prepared videos?',
            style: TextStyle(color: _ivory),
          ),

          content: const Text(
            'Locally prepared videos will be removed. '
            'Existing uploaded videos will not be affected.',

            style: TextStyle(color: _sage),
          ),

          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },

              child: const Text('Cancel', style: TextStyle(color: _sage)),
            ),

            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },

              child: const Text('Clear all', style: TextStyle(color: _danger)),
            ),
          ],
        );
      },
    );

    if (!mounted ||
        confirmed != true ||
        propertyId != widget.propertyId ||
        !_canInteract) {
      return;
    }

    setState(() {
      _prepared.clear();
      _error = null;
    });
    _reportState();
  }

  Future<bool> uploadPrepared() async {
    if (!_canInteract || !widget.uploadEnabled || _prepared.isEmpty) {
      return false;
    }

    final propertyId = widget.propertyId;
    final cancellation = MediaUploadCancellation();

    setState(() {
      _uploading = true;
      _cancellation = cancellation;
      _error = null;
      _uploadResult = null;
    });
    _reportState();

    try {
      final items = _prepared
          .map(
            (video) => PreparedMedia(
              id: video.id,
              fileName: video.fileName,
              type: PropertyMediaType.video,
              contentType: 'video/mp4',
              bytes: video.bytes,
              originalFileSize: video.fileSize,
              width: video.width,
              height: video.height,
              checksum: video.checksum,
              caption: video.caption,
            ),
          )
          .toList();

      final result = await _uploader.uploadBatch(
        propertyId: propertyId,
        items: items,
        cancellation: cancellation,
        onProgress: (progress) {
          if (mounted && propertyId == widget.propertyId) {
            setState(() => _uploadResult = progress);
          }
        },
      );

      if (!mounted || propertyId != widget.propertyId) {
        return false;
      }

      setState(() {
        _uploadResult = result;

        final attemptedIds = result.items
            .where(
              (item) => item.isCompleted || item.hasSession,
            )
            .map((item) => item.media.id)
            .toSet();

        _prepared.removeWhere((video) => attemptedIds.contains(video.id));

        if (result.hasFailures) {
          _error =
              '${result.failedItems} video upload(s) failed. Review the media library before selecting the files again.';
        }
      });
      return result.allCompleted && result.totalItems == items.length;
    } catch (_) {
      if (mounted && propertyId == widget.propertyId) {
        setState(() {
          _prepared.clear();
          _error = 'Upload interrupted. Review the media library before selecting the videos again.';
        });
      }
      return false;
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;
          _cancellation = null;
        });
        _reportState();
      }
    }
  }

  @override
  void dispose() {
    _requestId++;
    _cancellation?.cancel();
    _uploader.dispose();
    _prepared.clear();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _buildHeader(),

          const SizedBox(height: 24),

          _buildQuota(),

          const SizedBox(height: 20),

          if (!widget.enabled)
            _buildNotice(
              icon: Icons.lock_outline,
              message:
                  'Video preparation is unavailable '
                  'for this property.',
            )
          else
            _buildActions(),

          if (_busy) ...[const SizedBox(height: 20), _buildProgress()],

          if (_error != null) ...[const SizedBox(height: 16), _buildError()],

          const SizedBox(height: 24),

          _buildPreparedVideos(),

          const SizedBox(height: 20),

          _buildUploadSection(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          'PROPERTY EXPERIENCE',

          style: TextStyle(
            color: _gold,
            fontSize: 10,
            letterSpacing: 1.8,
            fontWeight: FontWeight.w600,
          ),
        ),

        SizedBox(height: 10),

        Text(
          'Video walkthroughs',

          style: TextStyle(
            color: _ivory,
            fontSize: 25,
            fontWeight: FontWeight.w500,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Give potential renters a closer look '
          'at your property with a video tour.',

          style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildQuota() {
    final progress = widget.maximumVideos <= 0
        ? 1.0
        : (_usedSlots / widget.maximumVideos).clamp(0.0, 1.0).toDouble();

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              const Icon(Icons.video_library_outlined, color: _gold, size: 20),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Video allowance',

                  style: TextStyle(color: _ivory, fontWeight: FontWeight.w600),
                ),
              ),

              Text(
                '$_usedSlots / ${widget.maximumVideos}',

                style: const TextStyle(
                  color: _gold,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),

            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: _border,
              color: _gold,
            ),
          ),

          const SizedBox(height: 12),

          Text(
            '${widget.existingVideoCount} existing · '
            '${_prepared.length} prepared · '
            '$_remainingSlots remaining',

            style: const TextStyle(color: _sage, fontSize: 12),
          ),

          const SizedBox(height: 8),

          const Text(
            'MP4 only · Compressed maximum 50 MB per video '
            '· Maximum 5 minutes',

            style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildActions() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 380;

        final gallery = _actionCard(
          icon: Icons.video_library_outlined,
          title: 'Select video',
          subtitle: 'Device gallery',
          onTap: _canPrepare ? () => _selectVideo(camera: false) : null,
        );

        final camera = _actionCard(
          icon: Icons.videocam_outlined,
          title: 'Record video',
          subtitle: 'Device camera',
          onTap: _canPrepare ? () => _selectVideo(camera: true) : null,
        );

        if (compact) {
          return Column(
            children: [gallery, const SizedBox(height: 12), camera],
          );
        }

        return Row(
          children: [
            Expanded(child: gallery),
            const SizedBox(width: 12),
            Expanded(child: camera),
          ],
        );
      },
    );
  }

  Widget _actionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Opacity(
      opacity: onTap == null ? 0.45 : 1,

      child: Material(
        color: _midnight,
        borderRadius: BorderRadius.circular(18),

        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),

          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),

            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _border),
            ),

            child: Column(
              children: [
                Icon(icon, color: _gold, size: 32),

                const SizedBox(height: 12),

                Text(
                  title,
                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  subtitle,
                  textAlign: TextAlign.center,

                  style: const TextStyle(color: _sage, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProgress() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(14),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          LinearProgressIndicator(
            value: _workflowProgress,
            color: _gold,
            backgroundColor: _border,
          ),

          const SizedBox(height: 12),

          Text(
            '${_workflowStage.label}...',

            style: const TextStyle(color: _ivory, fontWeight: FontWeight.w600),
          ),

          const SizedBox(height: 6),

          const Text(
            'The video is compressed on your device before upload, '
            'then verified by the secure media server.',

            style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
          ),

          const SizedBox(height: 12),

          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _workflow.cancel(),
              icon: const Icon(Icons.close, color: _danger, size: 18),
              label: const Text(
                'Cancel compression',
                style: TextStyle(color: _danger),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: _danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: _danger.withValues(alpha: 0.3)),
      ),

      child: Row(
        children: [
          const Icon(Icons.error_outline, color: _danger),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              _error ?? '',

              style: const TextStyle(color: _danger, fontSize: 13, height: 1.5),
            ),
          ),

          IconButton(
            tooltip: 'Dismiss error',

            onPressed: () {
              setState(() {
                _error = null;
              });
            },

            icon: const Icon(Icons.close, color: _danger, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildPreparedVideos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Prepared videos',

                style: TextStyle(
                  color: _ivory,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            if (_prepared.isNotEmpty)
              TextButton(
                onPressed: !_canInteract ? null : _clearPrepared,

                child: const Text(
                  'Clear all',
                  style: TextStyle(color: _danger),
                ),
              ),
          ],
        ),

        const SizedBox(height: 12),

        if (_prepared.isEmpty)
          _buildEmptyState()
        else ...[
          for (final video in _prepared)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),

              child: PreparedVideoCard(
                key: ValueKey(video.id),
                video: video,

                onRemove: !_canInteract ? null : () => _removeVideo(video),

                onEditCaption: !_canInteract ? null : () => _editCaption(video),
              ),
            ),

          Text(
            '${_prepared.length} prepared '
            '· $_formattedTotalSize total',

            style: const TextStyle(color: _sage, fontSize: 12),
          ),
        ],
      ],
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),

      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),

      child: const Column(
        children: [
          Icon(Icons.movie_creation_outlined, color: _gold, size: 44),

          SizedBox(height: 14),

          Text(
            'No prepared videos yet',

            style: TextStyle(
              color: _ivory,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Select an MP4 video to begin preparing '
            'your property walkthrough.',

            textAlign: TextAlign.center,

            style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildNotice({required IconData icon, required String message}) {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),

        border: Border.all(color: _gold.withValues(alpha: 0.25)),
      ),

      child: Row(
        children: [
          Icon(icon, color: _gold, size: 21),

          const SizedBox(width: 10),

          Expanded(
            child: Text(
              message,

              style: const TextStyle(color: _sage, fontSize: 12, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        if (!widget.uploadEnabled && widget.uploadDisabledReason != null)
          _buildNotice(
            icon: Icons.info_outline,
            message: widget.uploadDisabledReason!,
          ),
        if (_uploading)
          _buildNotice(
            icon: Icons.cloud_upload_outlined,
            message: 'Uploading and verifying prepared videos...',
          ),
        if (_uploadResult != null && _uploadResult!.items.isNotEmpty) ...[
          const SizedBox(height: 12),
          for (final item in _uploadResult!.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: LinearProgressIndicator(
                value: item.stage == MediaUploadStage.completed
                    ? 1
                    : item.stage == MediaUploadStage.uploading && item.bytesSent == 0
                        ? null
                        : item.transferProgress,
                backgroundColor: _border,
                color: item.isFailed ? _danger : _gold,
                minHeight: 7,
              ),
            ),
        ],
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: !_canInteract || !widget.uploadEnabled || _prepared.isEmpty
              ? null
              : uploadPrepared,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            backgroundColor: _gold,
            foregroundColor: _midnight,
            disabledBackgroundColor: _border,
            disabledForegroundColor: _sage,
          ),
          icon: const Icon(Icons.cloud_upload_outlined),
          label: Text(
            _uploading
                ? 'Uploading...'
                : !widget.uploadEnabled
                ? 'Cloud uploads unavailable'
                : 'Upload ${_prepared.length} '
                      '${_prepared.length == 1 ? 'video' : 'videos'}',
          ),
        ),
        if (_uploading) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _cancellation?.cancel(),
            icon: const Icon(Icons.cancel_outlined, color: _danger),
            label: const Text(
              'Cancel upload',
              style: TextStyle(color: _danger),
            ),
          ),
        ],
      ],
    );
  }
}
