import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';

import '../config/map_config.dart';
import '../models/property_map_item.dart';
import '../models/location_status.dart';
import '../services/location_controller.dart';
import '../services/property_map_filter.dart';
import '../widgets/current_location_button.dart';
import '../widgets/property_price_marker.dart';
import '../widgets/map_property_preview_card.dart';
import '../widgets/vrent_map.dart';

class RenterPropertyMapScreen extends StatefulWidget {
  const RenterPropertyMapScreen({
    super.key,
    required this.properties,
    required this.onViewProperty,
    this.photographBuilder,
  });

  final List<PropertyMapItem> properties;

  final ValueChanged<String> onViewProperty;

  final Widget Function(PropertyMapItem)? photographBuilder;

  @override
  State<RenterPropertyMapScreen> createState() =>
      _RenterPropertyMapScreenState();
}

class _RenterPropertyMapScreenState extends State<RenterPropertyMapScreen> {
  static const Color _midnight = Color(0xFF081F19);
  static const Color _forest = Color(0xFF102E25);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);

  final MapController _mapController = MapController();

  final LocationController _locationController = LocationController();

  final TextEditingController _searchController = TextEditingController();

  String? _selectedId;

  bool _availableOnly = false;
  bool _verifiedOnly = false;

  double _maximumPrice = 20000;

  bool _budgetEnabled = false;

  List<PropertyMapItem> get _visibleProperties {
    return PropertyMapFilter(
      query: _searchController.text,
      availableOnly: _availableOnly,
      verifiedOnly: _verifiedOnly,
      maximumPrice: _budgetEnabled ? _maximumPrice : null,
    ).apply(widget.properties);
  }

  PropertyMapItem? get _selectedProperty {
    for (final property in _visibleProperties) {
      if (property.id == _selectedId) {
        return property;
      }
    }

    return null;
  }

  void _selectProperty(PropertyMapItem property) {
    setState(() {
      _selectedId = property.id;
    });

    _mapController.move(property.point.toLatLng(), MapConfig.propertyZoom);
  }

  void _clearSelection() {
    setState(() {
      _selectedId = null;
    });
  }

  Future<void> _locateUser() async {
    if (_locationController.isLoading) return;

    await _locationController.requestLocation();

    if (!mounted) return;

    final location = _locationController.location;

    if (_locationController.hasLocation && location != null) {
      _mapController.move(location.point.toLatLng(), MapConfig.locationZoom);

      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(_locationController.result.message)));
  }

  void _refreshFilters() {
    setState(() {
      if (_selectedProperty == null) {
        _selectedId = null;
      }
    });
  }

  @override
  void didUpdateWidget(covariant RenterPropertyMapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (_selectedProperty == null) {
      _selectedId = null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _locationController.dispose();
    _mapController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final properties = _visibleProperties;
    final selected = _selectedProperty;

    return Scaffold(
      backgroundColor: _midnight,
      appBar: AppBar(
        backgroundColor: _midnight,
        foregroundColor: _ivory,
        title: const Text('Explore Map'),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'DISCOVER YOUR NEXT HOME',
                    style: TextStyle(
                      color: _gold,
                      fontSize: 10,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Explore nearby.',
                    style: TextStyle(
                      color: _ivory,
                      fontSize: 28,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 16),

                  TextField(
                    controller: _searchController,
                    onChanged: (_) => _refreshFilters(),
                    decoration: InputDecoration(
                      hintText: 'Search properties',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          _refreshFilters();
                        },
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('Available'),
                          selected: _availableOnly,
                          onSelected: (value) {
                            _availableOnly = value;
                            _refreshFilters();
                          },
                        ),

                        const SizedBox(width: 8),

                        FilterChip(
                          label: const Text('Verified owners'),
                          selected: _verifiedOnly,
                          onSelected: (value) {
                            _verifiedOnly = value;
                            _refreshFilters();
                          },
                        ),

                        const SizedBox(width: 8),

                        FilterChip(
                          label: const Text('Budget'),
                          selected: _budgetEnabled,
                          onSelected: (value) {
                            _budgetEnabled = value;
                            _refreshFilters();
                          },
                        ),
                      ],
                    ),
                  ),

                  if (_budgetEnabled) ...[
                    const SizedBox(height: 8),

                    Text(
                      'Maximum rent: '
                      '₱${_maximumPrice.round()}',
                      style: const TextStyle(color: _gold, fontSize: 12),
                    ),

                    Slider(
                      value: _maximumPrice,
                      min: 500,
                      max: 20000,
                      divisions: 39,
                      activeColor: _gold,
                      onChanged: (value) {
                        _maximumPrice = value;
                        _refreshFilters();
                      },
                    ),
                  ],

                  const SizedBox(height: 8),

                  Text(
                    '${properties.length} properties '
                    'on the map',
                    style: const TextStyle(color: _sage, fontSize: 12),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListenableBuilder(
                listenable: _locationController,
                builder: (context, _) {
                  final location = _locationController.location;

                  return Stack(
                    children: [
                      Positioned.fill(
                        child: VRentMap(
                          controller: _mapController,
                          initialCenter: MapConfig.defaultCenter,
                          onMapTap: (_) => _clearSelection(),
                          circles: [
                            if (location != null && location.accuracyMeters > 0)
                              CircleMarker(
                                point: location.point.toLatLng(),
                                radius: location.accuracyMeters,
                                useRadiusInMeter: true,
                                color: Colors.blue.withValues(alpha: 0.12),
                                borderColor: Colors.blue,
                                borderStrokeWidth: 1,
                              ),
                          ],
                          markers: [
                            if (location != null)
                              Marker(
                                point: location.point.toLatLng(),
                                width: 30,
                                height: 30,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.blue,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 3,
                                    ),
                                  ),
                                ),
                              ),

                            for (final property in properties)
                              Marker(
                                point: property.point.toLatLng(),
                                width: 110,
                                height: 44,
                                child: PropertyPriceMarker(
                                  key: ValueKey(property.id),
                                  price: property.price,
                                  selected: property.id == _selectedId,
                                  available: property.isAvailable,
                                  onTap: () => _selectProperty(property),
                                ),
                              ),
                          ],
                        ),
                      ),

                      Positioned(
                        top: 12,
                        left: 12,
                        child: CurrentLocationButton(
                          compact: true,
                          loading: _locationController.status.isLoading,
                          onPressed: _locateUser,
                        ),
                      ),

                      if (properties.isEmpty)
                        Positioned(
                          top: 70,
                          left: 16,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _forest,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Text(
                              'No matching properties '
                              'with map locations.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: _ivory),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),

            if (selected != null)
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.38,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(12),
                  child: MapPropertyPreviewCard(
                    title: selected.title,
                    propertyType: selected.propertyType,
                    location: selected.location,
                    price: selected.price,
                    availableSlots: selected.availableSlots,
                    ownerVerified: selected.ownerVerified,
                    photograph: widget.photographBuilder?.call(selected),
                    onClose: _clearSelection,
                    onViewDetails: () {
                      widget.onViewProperty(selected.id);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
