import 'package:material_ui/material_ui.dart';

import '../models/property_media.dart';
import '../screens/fullscreen_panorama_screen.dart';

class OwnerPanoramaPanel extends StatelessWidget {
  final List<PropertyMedia> panoramas;
  final VoidCallback? onAddPanorama;
  final int maximumPanoramas;
  final bool enabled;

  const OwnerPanoramaPanel({
    super.key,
    required this.panoramas,
    this.onAddPanorama,
    this.maximumPanoramas = 8,
    this.enabled = true,
  });

  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);
  static const Color _success = Color(0xFF55C995);
  static const Color _warning = Color(0xFFE6B85C);
  static const Color _danger = Color(0xFFE57373);

  List<PropertyMedia> get _items => panoramas
      .where((media) => media.isPanorama && !media.isDeleted)
      .toList(growable: false);

  int get _usedSlots => _items
      .where(
        (media) =>
            media.isReady ||
            media.isPending ||
            media.isProcessing ||
            media.isDeleting,
      )
      .length;

  int get _readyCount => _items.where((media) => media.isReady).length;

  int get _remainingSlots =>
      (maximumPanoramas - _usedSlots).clamp(0, maximumPanoramas).toInt();

  bool get _canAdd => enabled && _remainingSlots > 0 && onAddPanorama != null;

  double get _usage {
    if (maximumPanoramas <= 0) {
      return 1;
    }

    return (_usedSlots / maximumPanoramas).clamp(0.0, 1.0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _buildHeader(),

          const SizedBox(height: 20),

          _buildQuota(),

          const SizedBox(height: 20),

          _buildRequirements(),

          const SizedBox(height: 20),

          _buildAddButton(),

          const SizedBox(height: 24),

          const Divider(color: _border),

          const SizedBox(height: 16),

          const Text(
            'Your virtual tours',
            style: TextStyle(
              color: _ivory,
              fontSize: 17,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 14),

          if (_items.isEmpty)
            _buildEmptyState()
          else
            for (var index = 0; index < _items.length; index++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildPanoramaCard(context, _items[index], index),
              ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Icon(Icons.threesixty, color: _gold, size: 34),

        SizedBox(width: 14),

        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(
                'IMMERSIVE PROPERTY EXPERIENCE',

                style: TextStyle(
                  color: _gold,
                  fontSize: 10,
                  letterSpacing: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),

              SizedBox(height: 8),

              Text(
                '360° virtual tours',

                style: TextStyle(
                  color: _ivory,
                  fontSize: 23,
                  fontWeight: FontWeight.w500,
                ),
              ),

              SizedBox(height: 8),

              Text(
                'Help prospective renters explore '
                'your property through interactive '
                'panoramic images.',

                style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuota() {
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
              const Expanded(
                child: Text(
                  'Panorama allowance',

                  style: TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              Text(
                '$_usedSlots / $maximumPanoramas',

                style: const TextStyle(
                  color: _gold,
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),

            child: LinearProgressIndicator(
              value: _usage,
              minHeight: 8,
              color: _remainingSlots == 0 ? _warning : _gold,
              backgroundColor: _border,
            ),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: _buildStatistic('Ready', '$_readyCount', _success),
              ),

              Expanded(
                child: _buildStatistic('Remaining', '$_remainingSlots', _gold),
              ),

              Expanded(
                child: _buildStatistic('Maximum', '$maximumPanoramas', _ivory),
              ),
            ],
          ),

          const SizedBox(height: 12),

          const Text(
            'Estimated from current media records. '
            'Server quota determines actual upload eligibility.',

            style: TextStyle(color: _sage, fontSize: 11, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _buildStatistic(String label, String value, Color color) {
    return Column(
      children: [
        Text(
          value,

          style: TextStyle(
            color: color,
            fontSize: 23,
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 5),

        Text(label, style: const TextStyle(color: _sage, fontSize: 11)),
      ],
    );
  }

  Widget _buildRequirements() {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _gold.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),

        border: Border.all(color: _gold.withValues(alpha: 0.2)),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Row(
            children: [
              Icon(Icons.info_outline, color: _gold, size: 20),

              SizedBox(width: 8),

              Expanded(
                child: Text(
                  'Panorama requirements',

                  style: TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          _requirement('Equirectangular 360° image'),

          _requirement('Automatically cropped to a 2:1 aspect ratio'),

          _requirement('Smaller images are upscaled to 2048 × 1024'),

          _requirement('Recommended: 4096 × 2048'),

          _requirement('Maximum prepared file size: 20 MiB'),

          _requirement('JPEG, PNG or WebP input'),
        ],
      ),
    );
  }

  Widget _requirement(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          const Icon(Icons.check_circle_outline, color: _gold, size: 16),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              label,

              style: const TextStyle(color: _sage, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        ElevatedButton.icon(
          onPressed: _canAdd ? onAddPanorama : null,

          style: ElevatedButton.styleFrom(
            backgroundColor: _gold,
            foregroundColor: _midnight,

            padding: const EdgeInsets.symmetric(vertical: 16),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),

          icon: const Icon(Icons.add_photo_alternate_outlined),

          label: const Text(
            'Prepare 360° panorama',

            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),

        const SizedBox(height: 10),

        Text(
          _remainingSlots == 0
              ? 'Panorama allowance reached.'
              : 'Selected images will appear in your '
                    'prepared media queue before uploading.',

          textAlign: TextAlign.center,

          style: const TextStyle(color: _sage, fontSize: 11, height: 1.4),
        ),
      ],
    );
  }

  Widget _buildPanoramaCard(
    BuildContext context,
    PropertyMedia media,
    int index,
  ) {
    final statusColor = _statusColor(media);

    return Container(
      padding: const EdgeInsets.all(14),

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
              Container(
                width: 58,
                height: 58,

                decoration: BoxDecoration(
                  color: _forest,
                  borderRadius: BorderRadius.circular(12),
                ),

                child: const Icon(Icons.threesixty, color: _gold, size: 32),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      'Virtual tour ${index + 1}',

                      style: const TextStyle(
                        color: _ivory,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      media.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(color: _sage, fontSize: 11),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),

                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),

                  borderRadius: BorderRadius.circular(20),
                ),

                child: Text(
                  media.status.name,

                  style: TextStyle(
                    color: statusColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          Wrap(
            spacing: 12,
            runSpacing: 8,

            children: [
              if (media.hasDimensions)
                _buildMetadata(
                  Icons.high_quality_outlined,
                  '${media.width} × ${media.height}',
                ),

              _buildMetadata(Icons.storage_outlined, media.formattedFileSize),

              _buildMetadata(Icons.panorama_outlined, '360°'),
            ],
          ),

          if (media.caption.trim().isNotEmpty) ...[
            const SizedBox(height: 12),

            Text(
              media.caption,

              maxLines: 3,
              overflow: TextOverflow.ellipsis,

              style: const TextStyle(color: _sage, fontSize: 12, height: 1.5),
            ),
          ],

          if (media.isReady) ...[
            const SizedBox(height: 14),

            SizedBox(
              width: double.infinity,

              child: OutlinedButton.icon(
                onPressed: enabled ? () => _openPreview(context, media) : null,

                style: OutlinedButton.styleFrom(
                  foregroundColor: _gold,

                  side: const BorderSide(color: _border),
                ),

                icon: const Icon(Icons.visibility_outlined, size: 18),

                label: const Text('Preview virtual tour'),
              ),
            ),
          ],

          if (media.isFailed) ...[
            const SizedBox(height: 12),

            const Text(
              'This panorama could not be processed.',

              style: TextStyle(color: _danger, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetadata(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,

      children: [
        Icon(icon, color: _gold, size: 15),

        const SizedBox(width: 6),

        Text(value, style: const TextStyle(color: _sage, fontSize: 11)),
      ],
    );
  }

  Color _statusColor(PropertyMedia media) {
    if (media.isReady) {
      return _success;
    }

    if (media.isFailed) {
      return _danger;
    }

    if (media.isPending || media.isProcessing) {
      return _warning;
    }

    return _sage;
  }

  Future<void> _openPreview(BuildContext context, PropertyMedia media) async {
    if (!enabled || !media.isReady || !media.isPanorama) {
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullscreenPanoramaScreen(
          media: media,
          propertyTitle: 'Owner panorama preview',
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),

      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),

      child: const Column(
        children: [
          Icon(Icons.panorama_outlined, color: _gold, size: 46),

          SizedBox(height: 14),

          Text(
            'No virtual tours yet',

            style: TextStyle(
              color: _ivory,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Prepare your first 360° panorama '
            'to showcase your property.',

            textAlign: TextAlign.center,

            style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}
