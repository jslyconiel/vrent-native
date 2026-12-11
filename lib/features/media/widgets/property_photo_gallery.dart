import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../models/property_media_collection.dart';
import '../repositories/property_media_repository.dart';
import '../services/media_api_service.dart';

import 'secure_media_image.dart';
import 'property_cover_image.dart';
import 'fullscreen_gallery_button.dart';

class PropertyPhotoGallery extends StatefulWidget {
  final String propertyId;
  final String fallbackImageUrl;
  final double height;
  final bool showThumbnails;
  final bool showCaptions;

  const PropertyPhotoGallery({
    super.key,
    required this.propertyId,
    this.fallbackImageUrl = '',
    this.height = 320,
    this.showThumbnails = true,
    this.showCaptions = true,
  });

  @override
  State<PropertyPhotoGallery> createState() => _PropertyPhotoGalleryState();
}

class _PropertyPhotoGalleryState extends State<PropertyPhotoGallery> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _champagne = Color(0xFFE8D5AE);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final _repository = PropertyMediaRepository();
  final _api = MediaApiService();
  final _pageController = PageController();

  late Stream<List<PropertyMedia>> _stream;

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    _initializeStream();
  }

  void _initializeStream() {
    _stream = _repository.watchReadyMedia(widget.propertyId);
  }

  @override
  void didUpdateWidget(covariant PropertyPhotoGallery oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.propertyId != widget.propertyId) {
      _selectedIndex = 0;
      _initializeStream();

      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _api.dispose();
    super.dispose();
  }

  void _selectPhotograph(int index, int total) {
    if (index < 0 || index >= total) {
      return;
    }

    if (!_pageController.hasClients) {
      return;
    }

    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PropertyMedia>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _unavailable();
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _loading();
        }

        final collection = PropertyMediaCollection(
          items: snapshot.data ?? <PropertyMedia>[],
        );

        final photographs = collection.readyPhotographs;

        if (photographs.isEmpty) {
          return PropertyCoverImage(
            propertyId: widget.propertyId,
            fallbackImageUrl: widget.fallbackImageUrl,
            height: widget.height,
          );
        }

        final index = _selectedIndex.clamp(0, photographs.length - 1).toInt();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildMainGallery(photographs, index),

            const SizedBox(height: 14),

            _buildIndicators(photographs.length, index),

            if (widget.showThumbnails && photographs.length > 1) ...[
              const SizedBox(height: 16),

              _buildThumbnails(photographs, index),
            ],

            if (widget.showCaptions &&
                photographs[index].caption.isNotEmpty) ...[
              const SizedBox(height: 16),

              _buildCaption(photographs[index]),
            ],
          ],
        );
      },
    );
  }

  // ========================================
  // MAIN PHOTOGRAPH GALLERY
  // ========================================

  Widget _buildMainGallery(List<PropertyMedia> photographs, int index) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox(
        height: widget.height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: photographs.length,
              onPageChanged: (value) {
                if (mounted) {
                  setState(() {
                    _selectedIndex = value;
                  });
                }
              },
              itemBuilder: (context, position) {
                final media = photographs[position];

                return SecureMediaImage(
                  key: ValueKey('${media.propertyId}/${media.id}'),
                  media: media,
                  api: _api,
                  fit: BoxFit.cover,
                );
              },
            ),

            // Decorative gradient.
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 80,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xCC081F19)],
                    ),
                  ),
                ),
              ),
            ),

            // Photograph counter.
            Positioned(
              right: 14,
              bottom: 14,
              child: _counter(index + 1, photographs.length),
            ),

            // Fullscreen gallery button.
            Positioned(
              top: 14,
              right: 14,

              child: FullscreenGalleryButton(
                photographs: photographs,
                selectedIndex: index,
                propertyTitle: 'Property Gallery',
              ),
            ),

            // Selected cover label.
            if (photographs[index].isCover)
              Positioned(top: 14, left: 14, child: _coverLabel()),

            // Previous photograph.
            if (index > 0)
              Positioned(
                left: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _navigationButton(
                    icon: Icons.chevron_left,
                    tooltip: 'Previous photograph',
                    onPressed: () {
                      _selectPhotograph(index - 1, photographs.length);
                    },
                  ),
                ),
              ),

            // Next photograph.
            if (index < photographs.length - 1)
              Positioned(
                right: 12,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _navigationButton(
                    icon: Icons.chevron_right,
                    tooltip: 'Next photograph',
                    onPressed: () {
                      _selectPhotograph(index + 1, photographs.length);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ========================================
  // IMAGE COUNTER
  // ========================================

  Widget _counter(int current, int total) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _midnight.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _gold.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.photo_library_outlined, color: _gold, size: 16),

          const SizedBox(width: 7),

          Text(
            '$current / $total',
            style: const TextStyle(
              color: _ivory,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // COVER LABEL
  // ========================================

  Widget _coverLabel() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _gold,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star, size: 14, color: _midnight),

          SizedBox(width: 6),

          Text(
            'COVER PHOTO',
            style: TextStyle(
              color: _midnight,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // NAVIGATION BUTTON
  // ========================================

  Widget _navigationButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _midnight.withValues(alpha: 0.75),
        shape: BoxShape.circle,
        border: Border.all(color: _gold.withValues(alpha: 0.5)),
      ),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: _ivory, size: 26),
      ),
    );
  }

  // ========================================
  // PAGINATION INDICATORS
  // ========================================

  Widget _buildIndicators(int count, int selected) {
    if (count <= 1) {
      return const SizedBox.shrink();
    }

    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: List.generate(count, (index) {
          final active = index == selected;

          return GestureDetector(
            onTap: () {
              _selectPhotograph(index, count);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: active ? 24 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: active ? _gold : _border,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ========================================
  // PHOTOGRAPH THUMBNAILS
  // ========================================

  Widget _buildThumbnails(List<PropertyMedia> photographs, int selected) {
    return SizedBox(
      height: 82,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: photographs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final media = photographs[index];
          final active = selected == index;

          return GestureDetector(
            onTap: () {
              _selectPhotograph(index, photographs.length);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 108,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: _forest,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: active ? _gold : _border,
                  width: active ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SecureMediaImage(
                  key: ValueKey('thumbnail-${media.id}'),
                  media: media,
                  api: _api,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ========================================
  // PHOTOGRAPH CAPTION
  // ========================================

  Widget _buildCaption(PropertyMedia media) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.photo_outlined, color: _gold, size: 20),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ABOUT THIS PHOTOGRAPH',
                  style: TextStyle(
                    color: _champagne,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  media.caption,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ========================================
  // LOADING STATE
  // ========================================

  Widget _loading() {
    return Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Center(
        child: CircularProgressIndicator(color: _gold, strokeWidth: 2),
      ),
    );
  }

  // ========================================
  // ERROR STATE
  // ========================================

  Widget _unavailable() {
    return Container(
      height: widget.height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.photo_library_outlined, color: _gold, size: 42),

            const SizedBox(height: 12),

            const Text(
              'Gallery unavailable',
              style: TextStyle(color: _ivory, fontSize: 16),
            ),

            const SizedBox(height: 8),

            const Text(
              'Unable to load property photographs.',
              style: TextStyle(color: _sage, fontSize: 12),
            ),

            const SizedBox(height: 12),

            TextButton.icon(
              onPressed: () {
                setState(() {
                  _initializeStream();
                });
              },
              icon: const Icon(Icons.refresh, color: _gold),
              label: const Text('Try again', style: TextStyle(color: _gold)),
            ),
          ],
        ),
      ),
    );
  }
}
