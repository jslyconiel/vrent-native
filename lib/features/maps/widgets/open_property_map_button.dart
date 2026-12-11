import 'package:material_ui/material_ui.dart';

import '../models/property_map_item.dart';
import '../screens/renter_property_map_screen.dart';

class OpenPropertyMapButton extends StatelessWidget {
  final List<PropertyMapItem> properties;
  final ValueChanged<String> onViewProperty;
  final bool enabled;

  const OpenPropertyMapButton({
    super.key,
    required this.properties,
    required this.onViewProperty,
    this.enabled = true,
  });

  Future<void> _openMap(BuildContext context) async {
    final available = properties
        .where((property) => property.canDisplay)
        .toList();

    if (available.isEmpty) return;

    final selectedId = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (mapContext) {
          return RenterPropertyMapScreen(
            properties: available,
            onViewProperty: (propertyId) {
              Navigator.of(mapContext).pop(propertyId);
            },
          );
        },
      ),
    );

    if (!context.mounted || selectedId == null) return;

    if (available.any((property) => property.id == selectedId)) {
      onViewProperty(selectedId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = properties.where((property) => property.canDisplay).length;

    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: enabled && count > 0 ? () => _openMap(context) : null,
        icon: const Icon(Icons.map_outlined),
        label: Text('View $count properties on map'),
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFFC6A15B),
          backgroundColor: const Color(0xFF102E25),
          side: const BorderSide(color: Color(0xFFC6A15B)),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}
