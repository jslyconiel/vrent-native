import 'package:material_ui/material_ui.dart';

import '../models/nearby_search_radius.dart';

class NearbyRadiusSelector extends StatelessWidget {
  final NearbySearchRadius selectedRadius;

  final ValueChanged<NearbySearchRadius> onChanged;

  final bool enabled;

  const NearbyRadiusSelector({
    super.key,
    required this.selectedRadius,
    required this.onChanged,
    this.enabled = true,
  });

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _forest = Color(0xFF193D31);

  static const Color _midnight = Color(0xFF081F19);

  static const Color _champagne = Color(0xFFE8D5AE);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Search radius',
                style: TextStyle(
                  color: _sage,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),

            Text(
              selectedRadius.label,
              style: const TextStyle(
                color: _champagne,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: NearbySearchRadius.values.map((radius) {
            return _radiusChip(radius);
          }).toList(),
        ),

        const SizedBox(height: 12),

        const Text(
          'Distances are measured in a straight line '
          'from your selected location.',
          style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
        ),
      ],
    );
  }

  Widget _radiusChip(NearbySearchRadius radius) {
    final selected = radius == selectedRadius;

    return Opacity(
      opacity: enabled ? 1 : 0.45,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        child: Material(
          color: selected ? _gold : _forest,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: enabled ? () => onChanged(radius) : null,
            child: Container(
              constraints: const BoxConstraints(minWidth: 58, minHeight: 46),
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: selected ? _gold : _border),
              ),
              child: Text(
                radius.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? _midnight : _champagne,
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
