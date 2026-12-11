import 'package:material_ui/material_ui.dart';

import '../models/prepared_video.dart';

class PreparedVideoCard extends StatelessWidget {
  final PreparedVideo video;
  final VoidCallback? onRemove;
  final VoidCallback? onEditCaption;
  final VoidCallback? onPreview;

  const PreparedVideoCard({
    super.key,
    required this.video,
    this.onRemove,
    this.onEditCaption,
    this.onPreview,
  });

  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);
  static const Color _danger = Color(0xFFE57373);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,

                decoration: BoxDecoration(
                  color: _midnight,
                  borderRadius: BorderRadius.circular(14),
                ),

                child: const Icon(
                  Icons.video_library_outlined,
                  color: _gold,
                  size: 28,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    Text(
                      video.fileName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,

                      style: const TextStyle(
                        color: _ivory,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'VIDEO WALKTHROUGH',

                      style: TextStyle(
                        color: _gold,
                        fontSize: 10,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),

              if (onRemove != null)
                IconButton(
                  tooltip: 'Remove video',
                  onPressed: onRemove,

                  icon: const Icon(Icons.close, color: _danger),
                ),
            ],
          ),

          const SizedBox(height: 18),

          Wrap(
            spacing: 8,
            runSpacing: 8,

            children: [
              _chip(Icons.timer_outlined, video.formattedDuration),

              _chip(Icons.storage_outlined, video.formattedFileSize),

              _chip(Icons.high_quality_outlined, video.resolution),

              _chip(Icons.movie_outlined, 'MP4'),
            ],
          ),

          const SizedBox(height: 16),

          const Divider(color: _border),

          const SizedBox(height: 8),

          Text(
            video.caption.trim().isEmpty ? 'No caption added.' : video.caption,

            maxLines: 3,
            overflow: TextOverflow.ellipsis,

            style: const TextStyle(color: _sage, fontSize: 13, height: 1.5),
          ),

          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,

            children: [
              if (onPreview != null)
                OutlinedButton.icon(
                  onPressed: onPreview,

                  icon: const Icon(Icons.play_circle_outline, color: _gold),

                  label: const Text('Preview', style: TextStyle(color: _gold)),
                ),

              if (onEditCaption != null)
                TextButton.icon(
                  onPressed: onEditCaption,

                  icon: const Icon(Icons.edit_outlined, color: _gold),

                  label: const Text(
                    'Edit caption',
                    style: TextStyle(color: _gold),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 10),

          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),

            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),

            child: const Row(
              children: [
                Icon(Icons.info_outline, color: _gold, size: 18),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'Prepared locally. '
                    'Server verification is required.',

                    style: TextStyle(color: _gold, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),

      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(icon, color: _gold, size: 15),

          const SizedBox(width: 6),

          Text(label, style: const TextStyle(color: _ivory, fontSize: 11)),
        ],
      ),
    );
  }
}
