import 'package:material_ui/material_ui.dart';

import '../models/property_media_category.dart';
import '../models/property_media_collection.dart';

class PropertyMediaCategoryTabs extends StatelessWidget {
  final PropertyMediaCollection collection;
  final PropertyMediaCategory selected;
  final ValueChanged<PropertyMediaCategory> onChanged;

  const PropertyMediaCategoryTabs({
    super.key,
    required this.collection,
    required this.selected,
    required this.onChanged,
  });

  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  IconData _icon(PropertyMediaCategory category) {
    switch (category) {
      case PropertyMediaCategory.photographs:
        return Icons.photo_library_outlined;

      case PropertyMediaCategory.videos:
        return Icons.videocam_outlined;

      case PropertyMediaCategory.panoramas:
        return Icons.threesixty;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (
          int index = 0;
          index < PropertyMediaCategory.values.length;
          index++
        ) ...[
          if (index > 0) const SizedBox(width: 8),

          Expanded(child: _buildTab(PropertyMediaCategory.values[index])),
        ],
      ],
    );
  }

  Widget _buildTab(PropertyMediaCategory category) {
    final active = selected == category;
    final count = category.count(collection);

    return Semantics(
      button: true,
      selected: active,
      label: '${category.label}, $count items',

      child: Material(
        color: Colors.transparent,

        child: InkWell(
          borderRadius: BorderRadius.circular(16),

          onTap: () => onChanged(category),

          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),

            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),

            decoration: BoxDecoration(
              color: active ? _gold : _forest,

              borderRadius: BorderRadius.circular(16),

              border: Border.all(color: active ? _gold : _border),
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                Icon(
                  _icon(category),
                  color: active ? _midnight : _gold,
                  size: 26,
                ),

                const SizedBox(height: 10),

                Text(
                  '$count',

                  style: TextStyle(
                    color: active ? _midnight : _ivory,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  category.label,

                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,

                  style: TextStyle(
                    color: active ? _midnight : _sage,
                    fontSize: 11,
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
}
