import 'package:material_ui/material_ui.dart';

class PropertyMediaCountBadge extends StatelessWidget {
  final int photographs;
  final int videos;
  final int panoramas;

  const PropertyMediaCountBadge({
    super.key,
    this.photographs = 0,
    this.videos = 0,
    this.panoramas = 0,
  });

  static const Color _midnight = Color(0xFF081F19);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);

  @override
  Widget build(BuildContext context) {
    if (photographs <= 0 && videos <= 0 && panoramas <= 0) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),

      decoration: BoxDecoration(
        color: _midnight.withValues(alpha: 0.88),

        borderRadius: BorderRadius.circular(12),

        border: Border.all(color: _gold.withValues(alpha: 0.35)),
      ),

      child: Wrap(
        spacing: 12,
        runSpacing: 8,

        children: [
          if (photographs > 0)
            _item(Icons.photo_library_outlined, photographs, 'Photographs'),

          if (videos > 0)
            _item(Icons.videocam_outlined, videos, 'Video walkthroughs'),

          if (panoramas > 0)
            _item(Icons.threesixty, panoramas, 'Virtual tours'),
        ],
      ),
    );
  }

  Widget _item(IconData icon, int count, String label) {
    return Tooltip(
      message: '$count $label',

      child: Row(
        mainAxisSize: MainAxisSize.min,

        children: [
          Icon(icon, color: _gold, size: 16),

          const SizedBox(width: 5),

          Text(
            '$count',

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
}
