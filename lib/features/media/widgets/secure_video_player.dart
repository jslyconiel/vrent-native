import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../models/property_media.dart';
import '../services/media_api_service.dart';

import 'fullscreen_video_button.dart';

class SecureVideoPlayer extends StatefulWidget {
  final PropertyMedia media;
  final MediaApiService api;
  final bool autoPlay;
  final bool showFullscreenButton;

  const SecureVideoPlayer({
    super.key,
    required this.media,
    required this.api,
    this.autoPlay = false,
    this.showFullscreenButton = true,
  });

  @override
  State<SecureVideoPlayer> createState() => _SecureVideoPlayerState();
}

class _SecureVideoPlayerState extends State<SecureVideoPlayer>
    with WidgetsBindingObserver {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  VideoPlayerController? _controller;

  bool _loading = true;
  bool _muted = false;
  bool _showControls = true;

  String? _error;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _initialize();
  }

  @override
  void didUpdateWidget(covariant SecureVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.media.id != widget.media.id ||
        oldWidget.media.propertyId != widget.media.propertyId ||
        oldWidget.media.objectKey != widget.media.objectKey ||
        oldWidget.media.status != widget.media.status ||
        oldWidget.api != widget.api) {
      _initialize();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      _controller?.pause();
    }
  }

  Future<void> _initialize() async {
    final requestId = ++_requestId;

    final previous = _controller;
    _controller = null;

    previous?.removeListener(_onVideoChanged);

    setState(() {
      _loading = true;
      _error = null;
      _showControls = true;
    });

    VideoPlayerController? candidate;

    try {
      await previous?.dispose();

      if (!mounted || requestId != _requestId) {
        return;
      }

      if (!widget.media.isVideo || !widget.media.isReady) {
        throw StateError('Video is unavailable.');
      }

      final viewing = await widget.api.getMediaViewingUrl(
        propertyId: widget.media.propertyId,
        mediaId: widget.media.id,
      );

      if (!mounted || requestId != _requestId) {
        return;
      }

      final uri = Uri.parse(viewing.url.toString());

      if (uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty ||
          uri.hasFragment) {
        throw StateError('Invalid video URL.');
      }

      if (viewing.isExpired || !viewing.contentType.startsWith('video/')) {
        throw StateError('Video authorization expired.');
      }

      final controller = VideoPlayerController.networkUrl(
        uri,
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: false),
      );

      candidate = controller;

      await controller.initialize().timeout(const Duration(seconds: 30));

      if (!mounted || requestId != _requestId) {
        await controller.dispose();
        candidate = null;
        return;
      }

      await controller.setLooping(false);
      await controller.setVolume(_muted ? 0 : 1);

      if (!mounted || requestId != _requestId) {
        await controller.dispose();
        candidate = null;
        return;
      }

      controller.addListener(_onVideoChanged);

      setState(() {
        _controller = controller;
        _loading = false;
      });

      candidate = null;

      if (widget.autoPlay &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await controller.play();
      }
    } catch (_) {
      await candidate?.dispose();

      if (!mounted || requestId != _requestId) {
        return;
      }

      setState(() {
        _loading = false;
        _error = 'Unable to load this video walkthrough.';
      });
    }
  }

  void _onVideoChanged() {
    if (!mounted) {
      return;
    }

    final controller = _controller;

    if (controller == null) {
      return;
    }

    if (controller.value.hasError) {
      setState(() {
        _error = 'Video playback was interrupted.';
      });

      return;
    }

    setState(() {});
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;

    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    try {
      if (controller.value.isPlaying) {
        await controller.pause();
      } else {
        if (controller.value.position >= controller.value.duration) {
          await controller.seekTo(Duration.zero);
        }

        await controller.play();
      }
    } catch (_) {
      if (mounted && identical(controller, _controller)) {
        setState(() {
          _error = 'Unable to continue video playback.';
        });
      }
    }
  }

  Future<void> _toggleMute() async {
    final controller = _controller;

    if (controller == null) {
      return;
    }

    final muted = !_muted;

    try {
      await controller.setVolume(muted ? 0 : 1);

      if (mounted && identical(controller, _controller)) {
        setState(() {
          _muted = muted;
        });
      }
    } catch (_) {
      // Preserve the previous volume state.
    }
  }

  Future<void> _seekBy(int seconds) async {
    final controller = _controller;

    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    final duration = controller.value.duration.inMilliseconds;

    final current = controller.value.position.inMilliseconds;

    final target = (current + seconds * 1000).clamp(0, duration).toInt();

    try {
      await controller.seekTo(Duration(milliseconds: target));
    } catch (_) {
      if (mounted && identical(controller, _controller)) {
        setState(() {
          _error = 'Unable to seek through this video.';
        });
      }
    }
  }

  String _formatDuration(Duration duration) {
    final hours = duration.inHours;

    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');

    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');

    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }

    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _requestId++;

    WidgetsBinding.instance.removeObserver(this);

    _controller?.removeListener(_onVideoChanged);
    _controller?.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),

      clipBehavior: Clip.antiAlias,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          AspectRatio(aspectRatio: 16 / 9, child: _buildVideoArea()),

          if (widget.media.caption.trim().isNotEmpty) _buildCaption(),
        ],
      ),
    );
  }

  Widget _buildVideoArea() {
    if (_loading) {
      return _buildLoading();
    }

    if (_error != null) {
      return _buildError();
    }

    final controller = _controller;

    if (controller == null || !controller.value.isInitialized) {
      return _buildError();
    }

    return GestureDetector(
      onTap: () {
        setState(() {
          _showControls = !_showControls;
        });
      },

      child: Stack(
        fit: StackFit.expand,

        children: [
          const ColoredBox(color: Colors.black),

          Center(
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio > 0
                  ? controller.value.aspectRatio
                  : 16 / 9,

              child: VideoPlayer(controller),
            ),
          ),

          if (controller.value.isBuffering)
            const Center(child: CircularProgressIndicator(color: _gold)),

          if (_showControls) _buildControls(controller),
        ],
      ),
    );
  }

  Widget _buildControls(VideoPlayerController controller) {
    return Stack(
      fit: StackFit.expand,

      children: [
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,

                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Colors.black87,
                ],
              ),
            ),
          ),
        ),

        Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,

            children: [
              _controlButton(
                icon: Icons.replay_10,
                tooltip: 'Back 10 seconds',
                onPressed: () => _seekBy(-10),
              ),

              const SizedBox(width: 12),

              Material(
                color: _gold,
                shape: const CircleBorder(),

                child: IconButton(
                  tooltip: controller.value.isPlaying ? 'Pause' : 'Play',

                  iconSize: 32,

                  onPressed: _togglePlayback,

                  icon: Icon(
                    controller.value.isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,

                    color: _midnight,
                  ),
                ),
              ),

              const SizedBox(width: 12),

              _controlButton(
                icon: Icons.forward_10,
                tooltip: 'Forward 10 seconds',
                onPressed: () => _seekBy(10),
              ),
            ],
          ),
        ),

        Positioned(
          left: 12,
          right: 12,
          bottom: 6,

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              VideoProgressIndicator(
                controller,

                allowScrubbing: true,

                padding: const EdgeInsets.symmetric(vertical: 8),

                colors: const VideoProgressColors(
                  playedColor: _gold,
                  bufferedColor: _sage,
                  backgroundColor: _border,
                ),
              ),

              Row(
                children: [
                  Text(
                    '${_formatDuration(controller.value.position)}'
                    ' / '
                    '${_formatDuration(controller.value.duration)}',
                    style: const TextStyle(color: _ivory, fontSize: 12),
                  ),

                  const Spacer(),

                  IconButton(
                    tooltip: _muted ? 'Unmute' : 'Mute',

                    onPressed: _toggleMute,

                    icon: Icon(
                      _muted
                          ? Icons.volume_off_outlined
                          : Icons.volume_up_outlined,
                      color: _ivory,
                      size: 21,
                    ),
                  ),

                  if (widget.showFullscreenButton) ...[
                    const SizedBox(width: 8),

                    FullscreenVideoButton(
                      media: widget.media,

                      beforeOpen: () async {
                        await _controller?.pause();
                      },
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _controlButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.black54,
      shape: const CircleBorder(),

      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,

        icon: Icon(icon, color: _ivory, size: 26),
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          CircularProgressIndicator(color: _gold),

          SizedBox(height: 16),

          Text(
            'Preparing video walkthrough...',
            style: TextStyle(color: _sage, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.videocam_off_outlined, color: _gold, size: 32),

            const SizedBox(height: 8),

            Text(
              _error ?? 'Video is unavailable.',

              textAlign: TextAlign.center,

              style: const TextStyle(color: _ivory, fontSize: 13),
            ),

            TextButton.icon(
              onPressed: _initialize,

              icon: const Icon(Icons.refresh, color: _gold),

              label: const Text('Try again', style: TextStyle(color: _gold)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCaption() {
    return Container(
      width: double.infinity,
      color: _forest,
      padding: const EdgeInsets.all(16),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Text(
            'VIDEO WALKTHROUGH',

            style: TextStyle(
              color: _gold,
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.5,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            widget.media.caption,

            style: const TextStyle(color: _ivory, fontSize: 14, height: 1.5),
          ),
        ],
      ),
    );
  }
}
