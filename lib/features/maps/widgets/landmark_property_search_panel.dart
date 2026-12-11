import 'package:material_ui/material_ui.dart';

import '../models/landmark_directory_entry.dart';
import '../models/nearby_search_radius.dart';

import '../services/landmark_property_search_service.dart';

import 'nearby_radius_selector.dart';

class LandmarkPropertySearchPanel extends StatelessWidget {
  final List<LandmarkDirectoryEntry> landmarks;

  final LandmarkDirectoryEntry? selectedLandmark;

  final NearbySearchRadius radius;

  final bool enabled;

  final int? propertyCount;

  final ValueChanged<LandmarkDirectoryEntry> onLandmarkChanged;

  final ValueChanged<NearbySearchRadius> onRadiusChanged;

  final VoidCallback? onClearLandmark;

  const LandmarkPropertySearchPanel({
    super.key,
    required this.landmarks,
    required this.selectedLandmark,
    required this.radius,
    required this.onLandmarkChanged,
    required this.onRadiusChanged,
    this.enabled = true,
    this.propertyCount,
    this.onClearLandmark,
  });

  static const LandmarkPropertySearchService _service =
      LandmarkPropertySearchService();

  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _elevated = Color(0xFF193D31);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _champagne = Color(0xFFE8D5AE);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  static const Color _warning = Color(0xFFE6B85C);

  static const Color _success = Color(0xFF55C995);

  LandmarkDirectoryEntry? _resolveSelected(
    List<LandmarkDirectoryEntry> available,
  ) {
    final selected = selectedLandmark;

    if (selected == null) {
      return null;
    }

    for (final landmark in available) {
      if (landmark.id == selected.id) {
        return landmark;
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final available = _service.availableLandmarks(landmarks);

    final selected = _resolveSelected(available);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(),

          const SizedBox(height: 18),

          const Divider(color: _border),

          const SizedBox(height: 12),

          if (available.isEmpty)
            _unavailablePanel()
          else ...[
            _landmarkDropdown(available, selected),

            if (selected != null) ...[
              const SizedBox(height: 14),

              _selectedLandmarkCard(selected),

              if (onClearLandmark != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: enabled ? onClearLandmark : null,
                    child: const Text(
                      'Clear landmark',
                      style: TextStyle(color: _sage, fontSize: 12),
                    ),
                  ),
                ),
            ],

            const SizedBox(height: 18),

            NearbyRadiusSelector(
              selectedRadius: radius,
              enabled: enabled && selected != null,
              onChanged: onRadiusChanged,
            ),

            const SizedBox(height: 18),

            _resultPanel(selected),
          ],

          const SizedBox(height: 15),

          _footer(),
        ],
      ),
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: _elevated,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.location_city_rounded,
            color: _gold,
            size: 25,
          ),
        ),

        const SizedBox(width: 12),

        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Search near a landmark',
                style: TextStyle(
                  color: _ivory,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),

              SizedBox(height: 5),

              Text(
                'Live closer to your destination',
                style: TextStyle(color: _sage, fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // LANDMARK DROPDOWN
  // ==========================================

  Widget _landmarkDropdown(
    List<LandmarkDirectoryEntry> available,
    LandmarkDirectoryEntry? selected,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SELECT LANDMARK',
          style: TextStyle(
            color: _gold,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
          ),
        ),

        const SizedBox(height: 10),

        Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 4),
          decoration: BoxDecoration(
            color: _midnight,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: selected?.id,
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
              hint: const Text(
                'Choose a landmark',
                style: TextStyle(color: _sage, fontSize: 13),
              ),
              items: available.map((landmark) {
                return DropdownMenuItem<String>(
                  value: landmark.id,
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: _gold,
                        size: 19,
                      ),

                      const SizedBox(width: 9),

                      Expanded(
                        child: Text(
                          landmark.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: enabled
                  ? (id) {
                      if (id == null) {
                        return;
                      }

                      for (final landmark in available) {
                        if (landmark.id == id) {
                          onLandmarkChanged(landmark);

                          return;
                        }
                      }
                    }
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // SELECTED LANDMARK
  // ==========================================

  Widget _selectedLandmarkCard(LandmarkDirectoryEntry landmark) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          const Icon(Icons.place_rounded, color: _gold, size: 26),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  landmark.name,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Verified landmark coordinates',
                  style: TextStyle(color: _success, fontSize: 11),
                ),

                const SizedBox(height: 5),

                const Text(
                  'Oroquieta City, Misamis Occidental',
                  style: TextStyle(color: _sage, fontSize: 11, height: 1.4),
                ),
              ],
            ),
          ),

          const Icon(Icons.check_circle_rounded, color: _success, size: 21),
        ],
      ),
    );
  }

  // ==========================================
  // UNAVAILABLE LANDMARKS
  // ==========================================

  Widget _unavailablePanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.location_searching_rounded, color: _warning, size: 30),

          SizedBox(height: 12),

          Text(
            'Landmark search unavailable',
            style: TextStyle(
              color: _warning,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),

          SizedBox(height: 8),

          Text(
            'Verified landmark coordinates are '
            'not yet available. You can still '
            'browse properties or search using '
            'your current location.',
            style: TextStyle(color: _sage, fontSize: 12, height: 1.6),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // PROPERTY COUNT
  // ==========================================

  Widget _resultPanel(LandmarkDirectoryEntry? selected) {
    final count = propertyCount;

    String title;

    String subtitle;

    if (selected == null) {
      title = 'Select a landmark';
      subtitle = 'Choose your preferred destination.';
    } else if (count == null) {
      title = 'Searching nearby';
      subtitle = 'Calculating nearby property distances.';
    } else if (count == 0) {
      title = 'No nearby properties';
      subtitle = 'Try increasing your search radius.';
    } else {
      title = count == 1 ? '1 property nearby' : '$count properties nearby';

      subtitle = 'Within ${radius.label} of ${selected.name}.';
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _elevated,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(Icons.apartment_rounded, color: _gold, size: 28),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _champagne,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  subtitle,
                  style: const TextStyle(
                    color: _sage,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, color: _sage, size: 17),

        SizedBox(width: 8),

        Expanded(
          child: Text(
            'Only landmarks with verified coordinates '
            'are available. Distances are straight-line '
            'estimates, not actual walking routes.',
            style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
          ),
        ),
      ],
    );
  }
}
