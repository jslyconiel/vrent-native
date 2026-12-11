import 'package:material_ui/material_ui.dart';

import '../data/oroquieta_neighborhood_directory.dart';
import '../models/geo_point.dart';
import '../models/neighborhood_category.dart';
import '../services/neighborhood_proximity_service.dart';
import 'neighborhood_establishment_card.dart';

class PropertyNeighborhoodSection extends StatefulWidget {
  final GeoPoint origin;

  const PropertyNeighborhoodSection({super.key, required this.origin});

  @override
  State<PropertyNeighborhoodSection> createState() =>
      _PropertyNeighborhoodSectionState();
}

class _PropertyNeighborhoodSectionState
    extends State<PropertyNeighborhoodSection> {
  final _service = const NeighborhoodProximityService();

  NeighborhoodCategory? _category;

  double _radius = 3000;
  String _query = '';
  bool _essentialOnly = false;
  bool _showAll = false;

  static const _gold = Color(0xFFC6A15B);
  static const _forest = Color(0xFF102E25);
  static const _background = Color(0xFF081F19);
  static const _sage = Color(0xFFA9BFB1);
  static const _ivory = Color(0xFFF5F1E8);
  static const _border = Color(0xFF29483C);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              Icon(Icons.explore_outlined, color: _gold, size: 28),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Explore the neighborhood',
                  style: TextStyle(
                    color: _ivory,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          const Text(
            'Discover essential places near this property '
            'in Oroquieta City.',
            style: TextStyle(color: _sage, fontSize: 13, height: 1.5),
          ),

          const SizedBox(height: 20),

          if (!widget.origin.hasLocation)
            _emptyState(
              'Property location unavailable',
              'A valid property location is required.',
            )
          else if (!OroquietaNeighborhoodDirectory.isReady)
            _emptyState(
              'Neighborhood directory coming soon',
              'Verified establishments will appear here '
                  'once location information is available.',
            )
          else
            ..._buildNeighborhood(),
        ],
      ),
    );
  }

  List<Widget> _buildNeighborhood() {
    final results = _service.findNearbyFromDirectory(
      origin: widget.origin,
      radiusMeters: _radius,
      category: _category,
      essentialOnly: _essentialOnly,
      query: _query,
    );

    final visible = _showAll ? results : results.take(6).toList();

    return [
      TextField(
        onChanged: (value) {
          setState(() {
            _query = value;
            _showAll = false;
          });
        },
        style: const TextStyle(color: _ivory),
        decoration: InputDecoration(
          hintText: 'Search nearby establishments',
          hintStyle: const TextStyle(color: _sage, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: _gold),
          filled: true,
          fillColor: _background,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),

      const SizedBox(height: 18),

      const Text(
        'Categories',
        style: TextStyle(color: _ivory, fontWeight: FontWeight.w700),
      ),

      const SizedBox(height: 12),

      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _categoryChip(null, 'All', Icons.apps),
          for (final category in NeighborhoodCategory.values)
            _categoryChip(category, category.label, category.icon),
        ],
      ),

      const SizedBox(height: 20),

      const Text(
        'Search radius',
        style: TextStyle(color: _ivory, fontWeight: FontWeight.w700),
      ),

      const SizedBox(height: 10),

      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final radius in <double>[500, 1000, 3000, 5000, 10000])
            ChoiceChip(
              label: Text(
                radius < 1000
                    ? '${radius.round()} m'
                    : '${(radius / 1000).round()} km',
              ),
              selected: _radius == radius,
              selectedColor: _gold,
              labelStyle: TextStyle(
                color: _radius == radius ? _background : _ivory,
              ),
              onSelected: (_) {
                setState(() {
                  _radius = radius;
                  _showAll = false;
                });
              },
            ),
        ],
      ),

      const SizedBox(height: 12),

      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text(
          'Essential services only',
          style: TextStyle(color: _ivory, fontSize: 14),
        ),
        value: _essentialOnly,
        onChanged: (value) {
          setState(() {
            _essentialOnly = value;
            _showAll = false;
          });
        },
      ),

      const Divider(),

      const SizedBox(height: 12),

      Text(
        '${results.length} nearby establishments',
        style: const TextStyle(color: _gold, fontWeight: FontWeight.w700),
      ),

      const SizedBox(height: 14),

      if (results.isEmpty)
        _emptyState(
          'No matching establishments',
          'Try another category or increase the radius.',
        )
      else
        for (final item in visible)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: NeighborhoodEstablishmentCard(item: item),
          ),

      if (results.length > 6)
        TextButton.icon(
          onPressed: () {
            setState(() => _showAll = !_showAll);
          },
          icon: Icon(
            _showAll ? Icons.expand_less : Icons.expand_more,
            color: _gold,
          ),
          label: Text(
            _showAll
                ? 'Show less'
                : 'View all ${results.length} establishments',
            style: const TextStyle(color: _gold),
          ),
        ),

      const SizedBox(height: 8),

      const Text(
        'Distances are straight-line estimates from '
        'the property, not actual walking or driving routes.',
        style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
      ),
    ];
  }

  Widget _categoryChip(
    NeighborhoodCategory? category,
    String label,
    IconData icon,
  ) {
    final selected = _category == category;

    return ChoiceChip(
      avatar: Icon(icon, size: 16, color: selected ? _background : _gold),
      label: Text(label),
      selected: selected,
      selectedColor: _gold,
      labelStyle: TextStyle(
        color: selected ? _background : _ivory,
        fontSize: 12,
      ),
      onSelected: (_) {
        setState(() {
          _category = category;
          _showAll = false;
        });
      },
    );
  }

  Widget _emptyState(String title, String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          const Icon(Icons.location_searching, color: _gold, size: 40),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _ivory,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _sage, fontSize: 12, height: 1.6),
          ),
        ],
      ),
    );
  }
}
