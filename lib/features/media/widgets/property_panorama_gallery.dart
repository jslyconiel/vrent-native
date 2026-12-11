import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../services/media_api_service.dart';
import 'secure_panorama_viewer.dart';

class PropertyPanoramaGallery extends StatefulWidget {
  final List<PropertyMedia> panoramas;

  const PropertyPanoramaGallery({super.key, required this.panoramas});

  @override
  State<PropertyPanoramaGallery> createState() =>
      _PropertyPanoramaGalleryState();
}

class _PropertyPanoramaGalleryState extends State<PropertyPanoramaGallery> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final MediaApiService _api = MediaApiService();

  String? _selectedMediaId;

  List<PropertyMedia> get _readyPanoramas => widget.panoramas
      .where((media) => media.isPanorama && media.isReady)
      .toList(growable: false);

  @override
  void initState() {
    super.initState();
    _ensureSelection();
  }

  @override
  void didUpdateWidget(covariant PropertyPanoramaGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    _ensureSelection();
  }

  void _ensureSelection() {
    final items = _readyPanoramas;

    if (items.isEmpty) {
      _selectedMediaId = null;
      return;
    }

    final exists = items.any((media) => _identity(media) == _selectedMediaId);

    if (!exists) {
      _selectedMediaId = _identity(items.first);
    }
  }

  String _identity(PropertyMedia media) {
    return '${media.propertyId}/${media.id}';
  }

  PropertyMedia _selectedPanorama(List<PropertyMedia> items) {
    return items.firstWhere(
      (media) => _identity(media) == _selectedMediaId,
      orElse: () => items.first,
    );
  }

  void _selectPanorama(PropertyMedia media) {
    if (!media.isReady || !media.isPanorama) {
      return;
    }

    setState(() {
      _selectedMediaId = _identity(media);
    });
  }

  @override
  void dispose() {
    _api.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _readyPanoramas;

    if (items.isEmpty) {
      return _buildEmptyState();
    }

    final selected = _selectedPanorama(items);

    final selectedIndex = items.indexWhere(
      (media) => _identity(media) == _identity(selected),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        _buildHeader(items.length),

        const SizedBox(height: 18),

        LayoutBuilder(
          builder: (context, constraints) {
            final viewerHeight = (constraints.maxWidth * 0.62)
                .clamp(260.0, 520.0)
                .toDouble();

            return SecurePanoramaViewer(
              key: ValueKey('panorama-${_identity(selected)}'),

              media: selected,
              api: _api,
              height: viewerHeight,
              showInstructions: true,
              showFullscreenButton: true,
            );
          },
        ),

        const SizedBox(height: 16),

        _buildTourNavigation(items, selectedIndex),

        if (items.length > 1) ...[
          const SizedBox(height: 24),

          const Text(
            'Explore other spaces',

            style: TextStyle(
              color: _ivory,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Select another virtual tour to explore '
            'different areas of this property.',

            style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
          ),

          const SizedBox(height: 16),

          _buildTourList(items),
        ],

        const SizedBox(height: 20),

        _buildInformationNotice(),
      ],
    );
  }

  Widget _buildHeader(int count) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Container(
          width: 52,
          height: 52,

          decoration: BoxDecoration(
            color: _gold.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
          ),

          child: const Icon(Icons.threesixty, color: _gold, size: 30),
        ),

        const SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Text(
                'IMMERSIVE PROPERTY EXPERIENCE',

                style: TextStyle(
                  color: _gold,
                  fontSize: 10,
                  letterSpacing: 1.3,
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                'Step inside your future home.',

                style: TextStyle(
                  color: _ivory,
                  fontSize: 22,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                '$count interactive '
                '${count == 1 ? 'virtual tour' : 'virtual tours'} '
                'available.',

                style: const TextStyle(color: _sage, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTourNavigation(List<PropertyMedia> items, int index) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),

      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous virtual tour',

            onPressed: index > 0
                ? () => _selectPanorama(items[index - 1])
                : null,

            color: _gold,

            icon: const Icon(Icons.chevron_left, size: 28),
          ),

          Expanded(
            child: Column(
              children: [
                Text(
                  'Virtual tour ${index + 1} '
                  'of ${items.length}',

                  textAlign: TextAlign.center,

                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,

                  children: [
                    for (var i = 0; i < items.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),

                        width: i == index ? 20 : 7,
                        height: 7,

                        decoration: BoxDecoration(
                          color: i == index ? _gold : _border,

                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          IconButton(
            tooltip: 'Next virtual tour',

            onPressed: index < items.length - 1
                ? () => _selectPanorama(items[index + 1])
                : null,

            color: _gold,

            icon: const Icon(Icons.chevron_right, size: 28),
          ),
        ],
      ),
    );
  }

  Widget _buildTourList(List<PropertyMedia> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 520
            ? 2
            : 1;

        const spacing = 12.0;

        final width =
            (constraints.maxWidth - ((columns - 1) * spacing)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,

          children: [
            for (var index = 0; index < items.length; index++)
              SizedBox(
                width: width,

                child: _buildTourCard(items[index], index),
              ),
          ],
        );
      },
    );
  }

  Widget _buildTourCard(PropertyMedia media, int index) {
    final selected = _selectedMediaId == _identity(media);

    final caption = media.caption.trim();

    return Semantics(
      button: true,
      selected: selected,

      child: Material(
        color: _forest,
        borderRadius: BorderRadius.circular(18),

        child: InkWell(
          borderRadius: BorderRadius.circular(18),

          onTap: () => _selectPanorama(media),

          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),

            padding: const EdgeInsets.all(14),

            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),

              border: Border.all(
                color: selected ? _gold : _border,
                width: selected ? 1.5 : 1,
              ),
            ),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Container(
                  height: 110,
                  width: double.infinity,

                  decoration: BoxDecoration(
                    color: _midnight,

                    borderRadius: BorderRadius.circular(12),
                  ),

                  child: Stack(
                    children: [
                      const Center(
                        child: Icon(Icons.threesixty, color: _gold, size: 52),
                      ),

                      Positioned(
                        top: 10,
                        right: 10,

                        child: Icon(
                          selected
                              ? Icons.check_circle
                              : Icons.play_circle_outline,

                          color: selected ? _gold : _sage,

                          size: 23,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                Text(
                  'Virtual tour ${index + 1}',

                  style: TextStyle(
                    color: selected ? _gold : _ivory,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  caption.isNotEmpty ? caption : 'Explore this property space.',

                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    color: _sage,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),

                const SizedBox(height: 12),

                Wrap(
                  spacing: 10,
                  runSpacing: 6,

                  children: [
                    if (media.hasDimensions)
                      Text(
                        '${media.width} × ${media.height}',

                        style: const TextStyle(color: _sage, fontSize: 10),
                      ),

                    Text(
                      media.formattedFileSize,

                      style: const TextStyle(color: _sage, fontSize: 10),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Text(
                  selected ? 'Currently viewing' : 'Explore this space',

                  style: const TextStyle(
                    color: _gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInformationNotice() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.05),

        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: _gold.withValues(alpha: 0.18)),
      ),

      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(Icons.info_outline, color: _gold, size: 21),

          SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'Explore before you visit',

                  style: TextStyle(
                    color: _ivory,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                SizedBox(height: 6),

                Text(
                  'Virtual tours are provided by the '
                  'property owner. Actual furnishings '
                  'and property conditions may change. '
                  'Confirm important details before '
                  'making a booking.',

                  style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),

      child: const Column(
        children: [
          Icon(Icons.panorama_outlined, color: _gold, size: 52),

          SizedBox(height: 16),

          Text(
            'No virtual tours available',

            textAlign: TextAlign.center,

            style: TextStyle(
              color: _ivory,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),

          SizedBox(height: 10),

          Text(
            'The property owner has not published '
            'any interactive 360° panoramas yet. '
            'You can still explore the property '
            'photographs and available videos.',

            textAlign: TextAlign.center,

            style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
          ),
        ],
      ),
    );
  }
}
