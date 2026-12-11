import 'package:material_ui/material_ui.dart';

import '../data/oroquieta_landmarks.dart';
import '../models/landmark_directory_entry.dart';
import '../models/nearby_landmark.dart';

class LandmarkSelector extends StatefulWidget {
  const LandmarkSelector({
    super.key,
    required this.onSelected,
    this.selectedId,
    this.verifiedOnly = true,
  });

  final ValueChanged<LandmarkDirectoryEntry> onSelected;
  final String? selectedId;
  final bool verifiedOnly;

  @override
  State<LandmarkSelector> createState() => _LandmarkSelectorState();
}

class _LandmarkSelectorState extends State<LandmarkSelector> {
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final TextEditingController _searchController = TextEditingController();

  LandmarkCategory? _category;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  IconData _iconFor(LandmarkCategory category) {
    switch (category) {
      case LandmarkCategory.school:
      case LandmarkCategory.university:
        return Icons.school_outlined;

      case LandmarkCategory.hospital:
        return Icons.local_hospital_outlined;

      case LandmarkCategory.shopping:
        return Icons.shopping_bag_outlined;

      case LandmarkCategory.transportation:
        return Icons.directions_bus_outlined;

      case LandmarkCategory.government:
        return Icons.account_balance_outlined;

      case LandmarkCategory.workplace:
        return Icons.work_outline;

      case LandmarkCategory.other:
        return Icons.location_on_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = OroquietaLandmarks.search(
      _searchController.text,
      category: _category,
      verifiedOnly: widget.verifiedOnly,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'FIND YOUR IDEAL LOCATION',
          style: TextStyle(
            color: _gold,
            fontSize: 10,
            letterSpacing: 2,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Where do you need to be?',
          style: TextStyle(
            color: _ivory,
            fontSize: 25,
            fontWeight: FontWeight.w500,
          ),
        ),

        const SizedBox(height: 8),

        const Text(
          'Choose a destination within Oroquieta City.',
          style: TextStyle(color: _sage, height: 1.5),
        ),

        const SizedBox(height: 18),

        TextField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search schools or landmarks',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: IconButton(
              tooltip: 'Clear search',
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
              icon: const Icon(Icons.close),
            ),
          ),
        ),

        const SizedBox(height: 14),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _categoryChip(null, 'All'),

              for (final category in LandmarkCategory.values) ...[
                const SizedBox(width: 8),

                _categoryChip(category, category.label),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        Text(
          '${entries.length} destinations',
          style: const TextStyle(color: _sage, fontSize: 12),
        ),

        const SizedBox(height: 12),

        if (entries.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Center(
              child: Column(
                children: [
                  Icon(Icons.travel_explore_outlined, color: _gold, size: 40),

                  SizedBox(height: 12),

                  Text(
                    'No matching destinations',
                    style: TextStyle(color: _ivory),
                  ),

                  SizedBox(height: 8),

                  Text(
                    'Try another search or category.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _sage),
                  ),
                ],
              ),
            ),
          )
        else
          for (final entry in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildEntry(entry),
            ),
      ],
    );
  }

  Widget _categoryChip(LandmarkCategory? category, String label) {
    return FilterChip(
      label: Text(label),
      selected: _category == category,
      onSelected: (selected) {
        setState(() {
          _category = selected ? category : null;
        });
      },
    );
  }

  Widget _buildEntry(LandmarkDirectoryEntry entry) {
    final selected = widget.selectedId == entry.id;
    final available = entry.hasVerifiedLocation;

    return Material(
      color: _forest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: available ? () => widget.onSelected(entry) : null,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? _gold : _border,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(_iconFor(entry.category), color: _gold, size: 28),

              const SizedBox(width: 14),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.name,
                      style: const TextStyle(
                        color: _ivory,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      entry.category.label,
                      style: const TextStyle(color: _sage, fontSize: 12),
                    ),

                    if (!available) ...[
                      const SizedBox(height: 6),

                      const Text(
                        'Map location pending verification',
                        style: TextStyle(
                          color: Color(0xFFE6B85C),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              Icon(
                selected
                    ? Icons.check_circle
                    : available
                    ? Icons.chevron_right
                    : Icons.location_off_outlined,
                color: selected ? _gold : _sage,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
