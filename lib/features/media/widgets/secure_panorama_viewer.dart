import 'package:material_ui/material_ui.dart';
import 'package:panorama_viewer/panorama_viewer.dart';

import '../models/property_media.dart';
import '../models/media_viewing_url.dart';
import '../services/media_api_service.dart';

import 'fullscreen_panorama_button.dart';

class SecurePanoramaViewer extends StatefulWidget {
  final PropertyMedia media;
  final MediaApiService api;
  final double height;
  final bool showInstructions;
  final bool showFullscreenButton;

  const SecurePanoramaViewer({
    super.key,
    required this.media,
    required this.api,
    this.height = 320,
    this.showInstructions = true,
    this.showFullscreenButton = true,
  });

  @override
  State<SecurePanoramaViewer> createState() => _SecurePanoramaViewerState();
}

class _SecurePanoramaViewerState extends State<SecurePanoramaViewer> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  late Future<MediaViewingUrl> _viewingFuture;

  int _viewerRevision = 0;

  bool _showInstructions = true;

  bool get _canDisplay => widget.media.isPanorama && widget.media.isReady;

  @override
  void initState() {
    super.initState();

    _showInstructions = widget.showInstructions;

    _viewingFuture = _loadViewingUrl();
  }

  @override
  void didUpdateWidget(covariant SecurePanoramaViewer oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.media.id != widget.media.id ||
        oldWidget.media.propertyId != widget.media.propertyId ||
        oldWidget.media.objectKey != widget.media.objectKey ||
        oldWidget.media.status != widget.media.status ||
        oldWidget.media.type != widget.media.type ||
        oldWidget.api != widget.api) {
      _viewerRevision++;

      _showInstructions = widget.showInstructions;

      _viewingFuture = _loadViewingUrl();
    }

    if (oldWidget.showInstructions != widget.showInstructions) {
      _showInstructions = widget.showInstructions;
    }
  }

  Future<MediaViewingUrl> _loadViewingUrl() async {
    if (!_canDisplay) {
      throw StateError('Panorama is not available.');
    }

    final viewing = await widget.api.getMediaViewingUrl(
      propertyId: widget.media.propertyId,
      mediaId: widget.media.id,
    );

    final uri = Uri.parse(viewing.url.toString());

    if (uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasFragment) {
      throw StateError('Invalid panorama viewing URL.');
    }

    if (viewing.isExpired) {
      throw StateError('Panorama viewing URL has expired.');
    }

    if (!viewing.isImage) {
      throw StateError('Invalid panorama content type.');
    }

    return viewing;
  }

  void _retry() {
    if (!_canDisplay) {
      return;
    }

    setState(() {
      _viewerRevision++;

      _viewingFuture = _loadViewingUrl();
    });
  }

  void _resetView() {
    setState(() {
      _viewerRevision++;
    });
  }

  void _dismissInstructions() {
    setState(() {
      _showInstructions = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,

      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),

      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _buildHeader(),

            SizedBox(
              height: widget.height,

              child: FutureBuilder<MediaViewingUrl>(
                future: _viewingFuture,

                builder: (context, snapshot) {
                  if (!_canDisplay) {
                    return _buildUnavailable();
                  }

                  if (snapshot.connectionState != ConnectionState.done) {
                    return _buildLoading();
                  }

                  if (snapshot.hasError || !snapshot.hasData) {
                    return _buildError();
                  }

                  final viewing = snapshot.data!;

                  return _buildPanorama(viewing);
                },
              ),
            ),

            _buildFooter(),

            if (widget.media.caption.trim().isNotEmpty) _buildCaption(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),

      color: _forest,

      child: Row(
        children: [
          const Icon(Icons.threesixty, color: _gold, size: 25),

          const SizedBox(width: 10),

          const Expanded(
            child: Text(
              'Interactive virtual tour',

              style: TextStyle(
                color: _ivory,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),

            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),

            child: const Text(
              '360°',

              style: TextStyle(
                color: _gold,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPanorama(MediaViewingUrl viewing) {
    return Stack(
      fit: StackFit.expand,

      children: [
        PanoramaViewer(
          key: ValueKey(
            '${widget.media.propertyId}/'
            '${widget.media.id}/'
            '$_viewerRevision',
          ),

          animSpeed: 0,

          child: Image.network(viewing.url.toString()),
        ),

        Positioned(
          top: 12,
          left: 12,

          child: IgnorePointer(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),

              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),

              child: const Row(
                mainAxisSize: MainAxisSize.min,

                children: [
                  Icon(Icons.threesixty, color: _gold, size: 18),

                  SizedBox(width: 6),

                  Text(
                    '360° VIEW',

                    style: TextStyle(
                      color: _ivory,
                      fontSize: 10,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        Positioned(
          top: 12,
          right: 12,

          child: Material(
            color: Colors.black54,
            shape: const CircleBorder(),

            child: IconButton(
              tooltip: 'Reset view',

              onPressed: () {
                if (viewing.isExpired) {
                  _retry();
                } else {
                  _resetView();
                }
              },

              icon: const Icon(Icons.refresh, color: _ivory, size: 22),
            ),
          ),
        ),

        if (widget.showFullscreenButton)
          Positioned(
            top: 66,
            right: 12,
            child: FullscreenPanoramaButton(media: widget.media),
          ),
        if (_showInstructions)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,

            child: _buildInstructions(),
          ),
      ],
    );
  }

  Widget _buildInstructions() {
    return Container(
      padding: const EdgeInsets.all(12),

      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(14),
      ),

      child: Row(
        children: [
          const Icon(Icons.swipe_outlined, color: _gold, size: 25),

          const SizedBox(width: 12),

          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'Explore your surroundings',

                  style: TextStyle(
                    color: _ivory,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                SizedBox(height: 4),

                Text(
                  'Drag to look around. '
                  'Pinch to zoom on touch devices.',

                  style: TextStyle(color: _sage, fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Dismiss instructions',

            onPressed: _dismissInstructions,

            icon: const Icon(Icons.close, color: _ivory, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          CircularProgressIndicator(color: _gold),

          SizedBox(height: 18),

          Text(
            'Preparing virtual tour...',

            style: TextStyle(color: _ivory, fontWeight: FontWeight.w500),
          ),

          SizedBox(height: 6),

          Text(
            'Requesting authorized panorama access.',

            textAlign: TextAlign.center,

            style: TextStyle(color: _sage, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildUnavailable() {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(20),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Icon(Icons.panorama_outlined, color: _sage, size: 44),

            SizedBox(height: 14),

            Text(
              'Virtual tour unavailable',

              style: TextStyle(color: _ivory, fontWeight: FontWeight.w600),
            ),

            SizedBox(height: 8),

            Text(
              'This panorama is not ready for viewing.',

              textAlign: TextAlign.center,

              style: TextStyle(color: _sage, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.error_outline, color: _gold, size: 42),

            const SizedBox(height: 14),

            const Text(
              'Unable to load virtual tour',

              style: TextStyle(color: _ivory, fontWeight: FontWeight.w600),
            ),

            const SizedBox(height: 8),

            const Text(
              'The viewing link may have expired '
              'or the panorama may be unavailable.',

              textAlign: TextAlign.center,

              style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
            ),

            const SizedBox(height: 16),

            OutlinedButton.icon(
              onPressed: _retry,

              style: OutlinedButton.styleFrom(
                foregroundColor: _gold,

                side: const BorderSide(color: _gold),
              ),

              icon: const Icon(Icons.refresh),

              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      color: _forest,

      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),

      child: Wrap(
        spacing: 16,
        runSpacing: 10,

        children: [
          _buildInformation(Icons.threesixty, '360° panorama'),

          if (widget.media.hasDimensions)
            _buildInformation(
              Icons.high_quality_outlined,
              '${widget.media.width} × '
              '${widget.media.height}',
            ),

          _buildInformation(
            Icons.storage_outlined,
            widget.media.formattedFileSize,
          ),
        ],
      ),
    );
  }

  Widget _buildInformation(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Icon(icon, color: _gold, size: 16),

        const SizedBox(width: 6),

        Text(label, style: const TextStyle(color: _sage, fontSize: 11)),
      ],
    );
  }

  Widget _buildCaption() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: const BoxDecoration(
        color: _forest,

        border: Border(top: BorderSide(color: _border)),
      ),

      child: Text(
        widget.media.caption,

        style: const TextStyle(color: _ivory, fontSize: 13, height: 1.5),
      ),
    );
  }
}
