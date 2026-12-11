import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../services/media_api_service.dart';
import '../widgets/secure_media_image.dart';

class FullscreenPhotoViewer extends StatefulWidget {
  final List<PropertyMedia> photographs;
  final int initialIndex;
  final String propertyTitle;

  const FullscreenPhotoViewer({
    super.key,
    required this.photographs,
    this.initialIndex = 0,
    this.propertyTitle = 'Property Gallery',
  });

  @override
  State<FullscreenPhotoViewer> createState() => _FullscreenPhotoViewerState();
}

class _FullscreenPhotoViewerState extends State<FullscreenPhotoViewer> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final _api = MediaApiService();

  late final List<PropertyMedia> _photographs;
  late final PageController _pageController;

  int _selectedIndex = 0;
  bool _zoomed = false;
  bool _showCaption = true;

  @override
  void initState() {
    super.initState();

    _photographs = List.unmodifiable(
      widget.photographs.where((media) => media.isReady && media.isImage),
    );

    if (_photographs.isNotEmpty) {
      _selectedIndex = widget.initialIndex
          .clamp(0, _photographs.length - 1)
          .toInt();
    }

    _pageController = PageController(initialPage: _selectedIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _api.dispose();
    super.dispose();
  }

  void _navigate(int index) {
    if (_zoomed ||
        index < 0 ||
        index >= _photographs.length ||
        !_pageController.hasClients) {
      return;
    }

    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _midnight,

      appBar: AppBar(
        backgroundColor: _midnight,
        foregroundColor: _ivory,
        elevation: 0,

        leading: IconButton(
          tooltip: 'Close gallery',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.close),
        ),

        title: Text(
          widget.propertyTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: _ivory, fontSize: 17),
        ),

        actions: [
          IconButton(
            tooltip: _showCaption ? 'Hide caption' : 'Show caption',
            onPressed: () {
              setState(() {
                _showCaption = !_showCaption;
              });
            },
            icon: Icon(
              _showCaption ? Icons.info_outline : Icons.info,
              color: _gold,
            ),
          ),
        ],
      ),

      body: SafeArea(
        child: _photographs.isEmpty ? _buildEmptyState() : _buildViewer(),
      ),
    );
  }

  Widget _buildViewer() {
    final media = _photographs[_selectedIndex];

    return Column(
      children: [
        _buildCounter(),

        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pageController,

                physics: _zoomed
                    ? const NeverScrollableScrollPhysics()
                    : const PageScrollPhysics(),

                itemCount: _photographs.length,

                onPageChanged: (index) {
                  setState(() {
                    _selectedIndex = index;
                    _zoomed = false;
                  });
                },

                itemBuilder: (context, index) {
                  final photograph = _photographs[index];

                  return _ZoomablePhotograph(
                    key: ValueKey('${photograph.propertyId}/${photograph.id}'),

                    media: photograph,
                    api: _api,
                    active: index == _selectedIndex,

                    onZoomChanged: (zoomed) {
                      if (mounted &&
                          index == _selectedIndex &&
                          _zoomed != zoomed) {
                        setState(() {
                          _zoomed = zoomed;
                        });
                      }
                    },
                  );
                },
              ),

              if (!_zoomed && _selectedIndex > 0)
                Positioned(
                  left: 12,
                  top: 0,
                  bottom: 0,

                  child: Center(
                    child: _navigationButton(
                      icon: Icons.chevron_left,
                      tooltip: 'Previous photograph',
                      onPressed: () {
                        _navigate(_selectedIndex - 1);
                      },
                    ),
                  ),
                ),

              if (!_zoomed && _selectedIndex < _photographs.length - 1)
                Positioned(
                  right: 12,
                  top: 0,
                  bottom: 0,

                  child: Center(
                    child: _navigationButton(
                      icon: Icons.chevron_right,
                      tooltip: 'Next photograph',
                      onPressed: () {
                        _navigate(_selectedIndex + 1);
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),

        if (_showCaption && media.caption.trim().isNotEmpty)
          _buildCaption(media),

        _buildIndicators(),

        const Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, 20),

          child: Text(
            'Pinch or double-tap to zoom',
            textAlign: TextAlign.center,
            style: TextStyle(color: _sage, fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildCounter() {
    return Padding(
      padding: const EdgeInsets.all(12),

      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),

        decoration: BoxDecoration(
          color: _forest,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _border),
        ),

        child: Row(
          mainAxisSize: MainAxisSize.min,

          children: [
            const Icon(Icons.photo_library_outlined, color: _gold, size: 17),

            const SizedBox(width: 8),

            Text(
              '${_selectedIndex + 1} / ${_photographs.length}',
              style: const TextStyle(
                color: _ivory,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navigationButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: _midnight.withValues(alpha: 0.8),
      shape: const CircleBorder(),

      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,

        icon: Icon(icon, color: _gold, size: 30),
      ),
    );
  }

  Widget _buildCaption(PropertyMedia media) {
    return Container(
      width: double.infinity,

      constraints: const BoxConstraints(maxHeight: 140),

      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),

      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,

          children: [
            const Text(
              'ABOUT THIS PHOTOGRAPH',
              style: TextStyle(
                color: _gold,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.5,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              media.caption,
              style: const TextStyle(color: _ivory, fontSize: 14, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIndicators() {
    return Padding(
      padding: const EdgeInsets.all(12),

      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,

        children: List.generate(_photographs.length, (index) {
          final active = index == _selectedIndex;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: active ? 24 : 7,
            height: 7,

            decoration: BoxDecoration(
              color: active ? _gold : _border,
              borderRadius: BorderRadius.circular(20),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(Icons.photo_library_outlined, color: _gold, size: 52),

          SizedBox(height: 16),

          Text(
            'No photographs available',
            style: TextStyle(color: _ivory, fontSize: 17),
          ),
        ],
      ),
    );
  }
}

// ========================================
// ZOOMABLE PHOTOGRAPH
// ========================================

class _ZoomablePhotograph extends StatefulWidget {
  final PropertyMedia media;
  final MediaApiService api;
  final bool active;
  final ValueChanged<bool> onZoomChanged;

  const _ZoomablePhotograph({
    super.key,
    required this.media,
    required this.api,
    required this.active,
    required this.onZoomChanged,
  });

  @override
  State<_ZoomablePhotograph> createState() => _ZoomablePhotographState();
}

class _ZoomablePhotographState extends State<_ZoomablePhotograph> {
  final _controller = TransformationController();

  TapDownDetails? _doubleTapDetails;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_handleTransformation);
  }

  @override
  void didUpdateWidget(covariant _ZoomablePhotograph oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.active && !widget.active) {
      _controller.value = Matrix4.identity();
    }
  }

  void _handleTransformation() {
    final scale = _controller.value.getMaxScaleOnAxis();
    final zoomed = scale > 1.01;

    if (zoomed != _zoomed) {
      _zoomed = zoomed;

      if (widget.active) {
        widget.onZoomChanged(zoomed);
      }
    }
  }

  void _handleDoubleTap() {
    if (_zoomed) {
      _controller.value = Matrix4.identity();
      return;
    }

    final position = _doubleTapDetails?.localPosition;

    if (position == null) {
      return;
    }

    const scale = 2.5;

    final matrix = Matrix4.identity();

    matrix.setEntry(0, 0, scale);
    matrix.setEntry(1, 1, scale);
    matrix.setEntry(2, 2, scale);

    matrix.setEntry(0, 3, -position.dx * (scale - 1));

    matrix.setEntry(1, 3, -position.dy * (scale - 1));

    _controller.value = matrix;
  }

  @override
  void dispose() {
    _controller.removeListener(_handleTransformation);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) {
        _doubleTapDetails = details;
      },

      onDoubleTap: _handleDoubleTap,

      child: InteractiveViewer(
        transformationController: _controller,
        minScale: 1,
        maxScale: 5,
        panEnabled: _zoomed,
        scaleEnabled: true,
        clipBehavior: Clip.hardEdge,

        child: SecureMediaImage(
          media: widget.media,
          api: widget.api,
          fit: BoxFit.contain,
        ),
      ),
    );
  }
}
