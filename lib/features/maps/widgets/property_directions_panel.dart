import 'package:material_ui/material_ui.dart';

import '../models/geo_point.dart';
import '../services/property_directions_service.dart';

class PropertyDirectionsPanel extends StatefulWidget {
  final GeoPoint destination;
  final String propertyName;

  const PropertyDirectionsPanel({
    super.key,
    required this.destination,
    required this.propertyName,
  });

  @override
  State<PropertyDirectionsPanel> createState() =>
      _PropertyDirectionsPanelState();
}

class _PropertyDirectionsPanelState extends State<PropertyDirectionsPanel> {
  final _service = const PropertyDirectionsService();

  PropertyTravelMode _mode = PropertyTravelMode.walking;

  bool _opening = false;

  static const _gold = Color(0xFFC6A15B);
  static const _forest = Color(0xFF102E25);
  static const _background = Color(0xFF081F19);
  static const _elevated = Color(0xFF193D31);
  static const _sage = Color(0xFFA9BFB1);
  static const _ivory = Color(0xFFF5F1E8);
  static const _border = Color(0xFF29483C);

  Future<void> _openDirections() async {
    if (_opening || !widget.destination.hasLocation) {
      return;
    }

    setState(() => _opening = true);

    try {
      final opened = await _service.openDirections(
        destination: widget.destination,
        mode: _mode,
      );

      if (!mounted) return;

      if (!opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to open directions. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final valid = widget.destination.hasLocation;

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
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _elevated,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.directions_outlined,
                  color: _gold,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Get directions',
                      style: TextStyle(
                        color: _ivory,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Plan your visit to this property',
                      style: TextStyle(color: _sage, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Text(
            widget.propertyName,
            style: const TextStyle(
              color: _gold,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),

          const SizedBox(height: 6),

          const Text(
            'Oroquieta City, Misamis Occidental',
            style: TextStyle(color: _sage, fontSize: 12),
          ),

          const SizedBox(height: 20),

          if (!valid)
            const Text(
              'Directions are unavailable because this '
              'property has no valid map location.',
              style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _modeButton(
                    mode: PropertyTravelMode.walking,
                    icon: Icons.directions_walk_rounded,
                    label: 'Walking',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _modeButton(
                    mode: PropertyTravelMode.driving,
                    icon: Icons.directions_car_rounded,
                    label: 'Driving',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _opening ? null : _openDirections,
                icon: _opening
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.open_in_new_rounded),
                label: Text(
                  _opening ? 'Opening maps...' : 'Open in Google Maps',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _background,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            const Text(
              'Google Maps provides routes and estimated '
              'travel times based on your selected travel mode.',
              style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _modeButton({
    required PropertyTravelMode mode,
    required IconData icon,
    required String label,
  }) {
    final selected = _mode == mode;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? _gold : _elevated,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _opening ? null : () => setState(() => _mode = mode),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 18),
            child: Column(
              children: [
                Icon(icon, size: 28, color: selected ? _background : _gold),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? _background : _ivory,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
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
