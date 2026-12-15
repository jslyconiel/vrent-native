import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../models/property_media_category.dart';
import '../models/property_media_collection.dart';

import '../repositories/property_media_repository.dart';
import '../services/media_api_service.dart';

import 'property_media_category_tabs.dart';
import 'property_media_empty_state.dart';
import 'property_photo_gallery.dart';
import 'property_video_gallery.dart';
import 'property_panorama_gallery.dart';

class PropertyMediaSection extends StatefulWidget {
  final String propertyId;
  final String fallbackImageUrl;
  final double galleryHeight;

  const PropertyMediaSection({
    super.key,
    required this.propertyId,
    this.fallbackImageUrl = '',
    this.galleryHeight = 320,
  });

  @override
  State<PropertyMediaSection> createState() => _PropertyMediaSectionState();
}

class _PropertyMediaSectionState extends State<PropertyMediaSection> {
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _champagne = Color(0xFFE8D5AE);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final _repository = PropertyMediaRepository();
  final _api = MediaApiService();

  late Stream<List<PropertyMedia>> _stream;

  PropertyMediaCategory _selected = PropertyMediaCategory.photographs;

  @override
  void initState() {
    super.initState();
    _initializeStream();
  }

  void _initializeStream() {
    _stream = _repository.watchReadyMedia(widget.propertyId);
  }

  @override
  void didUpdateWidget(covariant PropertyMediaSection oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.propertyId != widget.propertyId) {
      _selected = PropertyMediaCategory.photographs;
      _initializeStream();
    }
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PropertyMedia>>(
      stream: _stream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildError();
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return _buildLoading();
        }

        final collection = PropertyMediaCollection(
          items: snapshot.data ?? <PropertyMedia>[],
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              _buildHeader(),

              const SizedBox(height: 20),

              PropertyMediaCategoryTabs(
                collection: collection,
                selected: _selected,

                onChanged: (category) {
                  setState(() {
                    _selected = category;
                  });
                },
              ),

              const SizedBox(height: 24),

              _buildCategoryHeading(collection),

              const SizedBox(height: 16),

              _buildSelectedContent(collection),
            ],
          ),
        );
      },
    );
  }

  // ========================================
  // SECTION HEADER
  // ========================================

  Widget _buildHeader() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Text(
          'PROPERTY EXPERIENCE',

          style: TextStyle(
            color: _gold,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 2,
          ),
        ),

        SizedBox(height: 10),

        Text(
          'Discover every detail.',

          style: TextStyle(
            color: _ivory,
            fontSize: 28,
            fontWeight: FontWeight.w600,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Take a closer look at your future home.',

          style: TextStyle(color: _sage, fontSize: 14, height: 1.5),
        ),
      ],
    );
  }

  // ========================================
  // CATEGORY HEADING
  // ========================================

  Widget _buildCategoryHeading(PropertyMediaCollection collection) {
    final count = _selected.count(collection);

    return Row(
      children: [
        Expanded(
          child: Text(
            _selected.title,

            style: const TextStyle(
              color: _ivory,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),

          decoration: BoxDecoration(
            color: _forest,

            borderRadius: BorderRadius.circular(20),

            border: Border.all(color: _border),
          ),

          child: Text(
            '$count ${count == 1 ? 'item' : 'items'}',

            style: const TextStyle(
              color: _champagne,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  // ========================================
  // SELECTED CATEGORY CONTENT
  // ========================================

  Widget _buildSelectedContent(PropertyMediaCollection collection) {
    final items = _selected.getItems(collection);

    switch (_selected) {
      case PropertyMediaCategory.photographs:
        if (items.isEmpty && widget.fallbackImageUrl.trim().isEmpty) {
          return PropertyMediaEmptyState(category: _selected);
        }

        return PropertyPhotoGallery(
          key: ValueKey(widget.propertyId),
          propertyId: widget.propertyId,
          fallbackImageUrl: widget.fallbackImageUrl,
          height: widget.galleryHeight,
        );

      case PropertyMediaCategory.videos:
        if (items.isEmpty) {
          return PropertyMediaEmptyState(category: _selected);
        }

        return PropertyVideoGallery(
          key: ValueKey('${widget.propertyId}-videos'),
          videos: items,
        );

      case PropertyMediaCategory.panoramas:
        return PropertyPanoramaGallery(
          key: ValueKey('${widget.propertyId}-panoramas'),
          panoramas: items,
        );
    }
  }

  // ========================================
  // LOADING STATE
  // ========================================

  Widget _buildLoading() {
    return Container(
      height: 220,
      width: double.infinity,

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
      ),

      child: const Center(
        child: CircularProgressIndicator(color: _gold, strokeWidth: 2),
      ),
    );
  }

  // ========================================
  // ERROR STATE
  // ========================================

  Widget _buildError() {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.all(24),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: _border),
      ),

      child: Column(
        children: [
          const Icon(Icons.broken_image_outlined, color: _gold, size: 40),

          const SizedBox(height: 14),

          const Text(
            'Property media unavailable',

            style: TextStyle(color: _ivory, fontSize: 16),
          ),

          const SizedBox(height: 10),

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
    );
  }
}
