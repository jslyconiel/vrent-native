import 'package:material_ui/material_ui.dart';

import '../models/property_media_category.dart';

class PropertyMediaEmptyState extends StatelessWidget {
  final PropertyMediaCategory category;

  const PropertyMediaEmptyState({super.key, required this.category});

  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  IconData get _icon {
    switch (category) {
      case PropertyMediaCategory.photographs:
        return Icons.photo_library_outlined;

      case PropertyMediaCategory.videos:
        return Icons.video_library_outlined;

      case PropertyMediaCategory.panoramas:
        return Icons.threesixty;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,

      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),

      decoration: BoxDecoration(
        color: _forest,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: _border),
      ),

      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Container(
            width: 72,
            height: 72,

            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.08),
              shape: BoxShape.circle,

              border: Border.all(color: _gold.withValues(alpha: 0.25)),
            ),

            child: Icon(_icon, size: 34, color: _gold),
          ),

          const SizedBox(height: 20),

          Text(
            category.title,

            textAlign: TextAlign.center,

            style: const TextStyle(
              color: _ivory,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 10),

          Text(
            category.emptyMessage,

            textAlign: TextAlign.center,

            style: const TextStyle(color: _sage, fontSize: 13, height: 1.6),
          ),

          const SizedBox(height: 8),

          const Text(
            'Check back when the property owner adds more media.',

            textAlign: TextAlign.center,

            style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }
}
