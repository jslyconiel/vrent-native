import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';

import '../config/map_config.dart';
import '../models/geo_point.dart';
import '../models/property_location_selection.dart';
import '../screens/property_location_picker_screen.dart';
import 'vrent_map.dart';

class PropertyLocationField extends StatelessWidget {
  const PropertyLocationField({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.requiredLocation = false,
  });

  final GeoPoint? value;

  final ValueChanged<GeoPoint?> onChanged;

  final bool enabled;

  final bool requiredLocation;

  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);
  static const Color _success = Color(0xFF55C995);

  bool get _hasLocation => value?.hasLocation ?? false;

  Future<void> _openPicker(BuildContext context) async {
    if (!enabled) {
      return;
    }

    final selection = await Navigator.of(context)
        .push<PropertyLocationSelection>(
          MaterialPageRoute(
            builder: (_) =>
                PropertyLocationPickerScreen(initialLocation: value),
          ),
        );

    if (!context.mounted || selection == null || !selection.isValid) {
      return;
    }

    onChanged(selection.point);
  }

  Future<void> _removeLocation(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Remove property location?'),
          content: const Text(
            'Renters may no longer be able '
            'to find this property on the map.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),

            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (context.mounted && confirmed == true) {
      onChanged(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final point = value;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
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
              const Icon(Icons.location_on_outlined, color: _gold),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  requiredLocation
                      ? 'Property map location *'
                      : 'Property map location',
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          const Text(
            'Help renters find your property '
            'by adding its exact map location.',
            style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
          ),

          const SizedBox(height: 16),

          if (_hasLocation && point != null) ...[
            SizedBox(
              height: 200,
              width: double.infinity,
              child: VRentMap(
                key: ValueKey(point.formattedCoordinates),
                initialCenter: point.toLatLng(),
                initialZoom: MapConfig.propertyZoom,
                interactive: false,
                showZoomControls: false,
                markers: [
                  Marker(
                    point: point.toLatLng(),
                    width: 50,
                    height: 50,
                    alignment: Alignment.topCenter,
                    child: const Icon(
                      Icons.location_on,
                      color: _gold,
                      size: 46,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            const Row(
              children: [
                Icon(Icons.check_circle_outline, color: _success, size: 18),

                SizedBox(width: 8),

                Text(
                  'Location selected',
                  style: TextStyle(
                    color: _success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              point.formattedCoordinates,
              style: const TextStyle(color: _sage, fontSize: 12),
            ),
          ] else
            Container(
              height: 150,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFF081F19),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.map_outlined, color: _gold, size: 38),

                  SizedBox(height: 12),

                  Text('No property pin yet', style: TextStyle(color: _sage)),
                ],
              ),
            ),

          const SizedBox(height: 16),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: enabled ? () => _openPicker(context) : null,
              icon: const Icon(Icons.edit_location_alt_outlined),
              label: Text(
                _hasLocation
                    ? 'Change property location'
                    : 'Pin property on map',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: _gold,
                minimumSize: const Size(0, 48),
                side: const BorderSide(color: _gold),
              ),
            ),
          ),

          if (_hasLocation && !requiredLocation && enabled)
            Center(
              child: TextButton(
                onPressed: () {
                  _removeLocation(context);
                },
                child: const Text(
                  'Remove location',
                  style: TextStyle(color: Color(0xFFE57373)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
