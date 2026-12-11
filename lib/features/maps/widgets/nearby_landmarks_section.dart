import 'package:material_ui/material_ui.dart';

import '../models/geo_point.dart';
import '../models/nearby_landmark.dart';
import '../services/landmark_proximity_service.dart';
import 'landmark_proximity_card.dart';

class NearbyLandmarksSection extends StatefulWidget {
  const NearbyLandmarksSection({
    super.key,
    required this.propertyLocation,
    required this.landmarks,
    this.onLandmarkSelected,
  });

  final GeoPoint propertyLocation;

  final List<NearbyLandmark> landmarks;

  final ValueChanged<NearbyLandmark>? onLandmarkSelected;

  @override
  State<NearbyLandmarksSection> createState() => _NearbyLandmarksSectionState();
}

class _NearbyLandmarksSectionState extends State<NearbyLandmarksSection> {
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);

  final LandmarkProximityService _service = const LandmarkProximityService();

  LandmarkCategory? _category;

  double _radius = 5000;

  @override
  Widget build(BuildContext context) {
    final nearby = _service.findNearby(
      origin: widget.propertyLocation,
      landmarks: widget.landmarks,
      maximumDistanceMeters: _radius,
      category: _category,
      limit: 10,
    );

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
          const Text(
            'LOCATION & SURROUNDINGS',
            style: TextStyle(
              color: _gold,
              fontSize: 10,
              letterSpacing: 2,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 10),

          const Text(
            'Closer to what matters.',
            style: TextStyle(
              color: _ivory,
              fontSize: 25,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Explore schools, universities and '
            'essential destinations near this property.',
            style: TextStyle(color: _sage, height: 1.5),
          ),

          const SizedBox(height: 18),

          if (!widget.propertyLocation.hasLocation)
            _emptyState(
              Icons.location_off_outlined,
              'Property location unavailable',
              'The owner has not added a valid map pin.',
            )
          else ...[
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

            Row(
              children: [
                const Expanded(
                  child: Text('Search radius', style: TextStyle(color: _sage)),
                ),

                Text(
                  '${(_radius / 1000).toStringAsFixed(1)} km',
                  style: const TextStyle(
                    color: _gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),

            Slider(
              value: _radius,
              min: 500,
              max: 10000,
              divisions: 19,
              activeColor: _gold,
              onChanged: (value) {
                setState(() {
                  _radius = value;
                });
              },
            ),

            Text(
              '${nearby.length} nearby destinations shown',
              style: const TextStyle(color: _sage, fontSize: 12),
            ),

            const SizedBox(height: 14),

            if (nearby.isEmpty)
              _emptyState(
                Icons.travel_explore_outlined,
                'No matching landmarks',
                'Try a different category or '
                    'increase the search radius.',
              )
            else
              for (final proximity in nearby)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: LandmarkProximityCard(
                    proximity: proximity,
                    onTap: widget.onLandmarkSelected == null
                        ? null
                        : () {
                            widget.onLandmarkSelected!(proximity.landmark);
                          },
                  ),
                ),

            const SizedBox(height: 12),

            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: _gold, size: 18),

                SizedBox(width: 8),

                Expanded(
                  child: Text(
                    'Distances are calculated in a '
                    'straight line. Actual walking and '
                    'driving distances may be longer.',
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

  Widget _emptyState(IconData icon, String title, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(icon, color: _gold, size: 36),

          const SizedBox(height: 12),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _ivory, fontWeight: FontWeight.w700),
          ),

          const SizedBox(height: 8),

          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _sage, height: 1.5),
          ),
        ],
      ),
    );
  }
}
