import 'package:material_ui/material_ui.dart';

import '../models/prepared_media.dart';

class PreparedMediaCard extends StatelessWidget {
  final PreparedMedia media;

  final VoidCallback? onRemove;

  final VoidCallback? onEditCaption;

  const PreparedMediaCard({
    super.key,
    required this.media,
    this.onRemove,
    this.onEditCaption,
  });

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _forest,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: _border),
      ),

      clipBehavior: Clip.antiAlias,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          _buildPreview(),

          Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  media.fileName,

                  maxLines: 1,

                  overflow: TextOverflow.ellipsis,

                  style: const TextStyle(
                    color: _ivory,

                    fontSize: 14,

                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 8),

                Text(
                  '${media.width} × ${media.height}'
                  '  •  ${media.formattedFileSize}',

                  style: const TextStyle(color: _sage, fontSize: 12),
                ),

                if (media.savedBytes > 0) ...[
                  const SizedBox(height: 12),

                  _buildCompressionInfo(),
                ],

                if (media.caption.isNotEmpty) ...[
                  const SizedBox(height: 12),

                  Text(
                    media.caption,

                    maxLines: 2,

                    overflow: TextOverflow.ellipsis,

                    style: const TextStyle(color: _sage, fontSize: 12),
                  ),
                ],

                const SizedBox(height: 12),

                Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,

                      color: _gold,

                      size: 16,
                    ),

                    const SizedBox(width: 6),

                    const Expanded(
                      child: Text(
                        'Prepared for upload',

                        style: TextStyle(color: _gold, fontSize: 11),
                      ),
                    ),

                    if (onEditCaption != null)
                      IconButton(
                        onPressed: onEditCaption,

                        tooltip: 'Edit caption',

                        icon: const Icon(
                          Icons.edit_outlined,

                          color: _sage,

                          size: 18,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreview() {
    return AspectRatio(
      aspectRatio: 16 / 10,

      child: Stack(
        fit: StackFit.expand,

        children: [
          Image.memory(
            media.bytes,

            fit: BoxFit.cover,

            cacheWidth: 640,

            errorBuilder: (context, error, stackTrace) {
              return const Center(
                child: Icon(
                  Icons.broken_image_outlined,

                  color: _sage,

                  size: 40,
                ),
              );
            },
          ),

          Positioned(
            top: 12,

            left: 12,

            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),

              decoration: BoxDecoration(
                color: const Color(0xE6081F19),

                borderRadius: BorderRadius.circular(20),
              ),

              child: Row(
                mainAxisSize: MainAxisSize.min,

                children: [
                  Icon(
                    media.isPanorama
                        ? Icons.panorama_outlined
                        : Icons.image_outlined,

                    size: 14,

                    color: _gold,
                  ),

                  const SizedBox(width: 6),

                  Text(
                    media.isPanorama ? '360° Panorama' : 'Photograph',

                    style: const TextStyle(color: _ivory, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),

          if (onRemove != null)
            Positioned(
              top: 8,

              right: 8,

              child: Material(
                color: const Color(0xE6081F19),

                shape: const CircleBorder(),

                child: IconButton(
                  onPressed: onRemove,

                  tooltip: 'Remove photograph',

                  icon: const Icon(Icons.close, color: _ivory, size: 18),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCompressionInfo() {
    final progress = (media.compressionPercentage / 100)
        .clamp(0.0, 1.0)
        .toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Storage saved',

                style: TextStyle(color: _sage, fontSize: 11),
              ),
            ),

            Text(
              '${media.compressionPercentage.toStringAsFixed(0)}%',

              style: const TextStyle(
                color: _gold,

                fontSize: 12,

                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),

        const SizedBox(height: 6),

        ClipRRect(
          borderRadius: BorderRadius.circular(8),

          child: LinearProgressIndicator(
            value: progress,

            minHeight: 5,

            backgroundColor: _border,

            valueColor: const AlwaysStoppedAnimation<Color>(_gold),
          ),
        ),

        const SizedBox(height: 6),

        Text(
          '${media.formattedOriginalSize}'
          ' → ${media.formattedFileSize}',

          style: const TextStyle(color: _sage, fontSize: 11),
        ),
      ],
    );
  }
}
