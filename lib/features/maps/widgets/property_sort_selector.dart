import 'package:material_ui/material_ui.dart';

import '../models/property_sort_option.dart';

class PropertySortSelector extends StatelessWidget {
  final PropertySortOption selectedOption;

  final ValueChanged<PropertySortOption> onChanged;

  final bool hasLocation;

  final bool enabled;

  final bool showDescription;

  const PropertySortSelector({
    super.key,
    required this.selectedOption,
    required this.onChanged,
    this.hasLocation = false,
    this.enabled = true,
    this.showDescription = true,
  });

  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _elevated = Color(0xFF193D31);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _champagne = Color(0xFFE8D5AE);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  IconData _optionIcon(PropertySortOption option) {
    switch (option) {
      case PropertySortOption.nearest:
        return Icons.near_me_outlined;

      case PropertySortOption.lowestPrice:
        return Icons.arrow_downward_rounded;

      case PropertySortOption.highestPrice:
        return Icons.arrow_upward_rounded;

      case PropertySortOption.mostAvailable:
        return Icons.bed_outlined;

      case PropertySortOption.alphabetical:
        return Icons.sort_by_alpha_rounded;

      case PropertySortOption.verifiedFirst:
        return Icons.verified_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final effectiveOption = selectedOption.resolve(hasLocation: hasLocation);

    final options = PropertySortOption.availableOptions(
      hasLocation: hasLocation,
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _elevated,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.sort_rounded, color: _gold, size: 23),
              ),

              const SizedBox(width: 12),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sort properties',
                      style: TextStyle(
                        color: _ivory,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    SizedBox(height: 4),

                    Text(
                      'Arrange your search results',
                      style: TextStyle(color: _sage, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
            decoration: BoxDecoration(
              color: _midnight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<PropertySortOption>(
                value: effectiveOption,
                isExpanded: true,
                dropdownColor: _elevated,
                borderRadius: BorderRadius.circular(12),
                iconEnabledColor: _gold,
                iconDisabledColor: _sage,
                style: const TextStyle(
                  color: _champagne,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                items: options.map((option) {
                  return DropdownMenuItem<PropertySortOption>(
                    value: option,
                    child: Row(
                      children: [
                        Icon(_optionIcon(option), color: _gold, size: 19),

                        const SizedBox(width: 10),

                        Expanded(
                          child: Text(
                            option.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: enabled
                    ? (option) {
                        if (option != null) {
                          onChanged(option);
                        }
                      }
                    : null,
              ),
            ),
          ),

          if (showDescription) ...[
            const SizedBox(height: 12),

            Text(
              effectiveOption.description,
              style: const TextStyle(color: _sage, fontSize: 11, height: 1.5),
            ),
          ],

          if (!hasLocation) ...[
            const SizedBox(height: 10),

            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: _gold, size: 16),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'Select a location to unlock '
                    'nearest property sorting.',
                    style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
