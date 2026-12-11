import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';

import 'features/maps/models/geo_point.dart';
import 'features/maps/models/nearby_search_radius.dart';

import 'features/maps/services/nearby_property_service.dart';

import 'features/maps/models/property_sort_option.dart';

import 'features/maps/services/property_sort_service.dart';

import 'features/maps/widgets/property_sort_selector.dart';

import 'features/maps/widgets/nearby_search_panel.dart';

import 'models/room.dart';

void main() {
  runApp(const NearbySearchPreviewApp());
}

class NearbySearchPreviewApp extends StatelessWidget {
  const NearbySearchPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const NearbySearchPreviewScreen(),
    );
  }
}

class NearbySearchPreviewScreen extends StatefulWidget {
  const NearbySearchPreviewScreen({super.key});

  @override
  State<NearbySearchPreviewScreen> createState() =>
      _NearbySearchPreviewScreenState();
}

class _NearbySearchPreviewScreenState extends State<NearbySearchPreviewScreen> {
  final NearbyPropertyService _service = const NearbyPropertyService();

  final PropertySortService _sortService = const PropertySortService();

  PropertySortOption _sortOption = PropertySortOption.defaultOption;

  NearbySearchRadius _radius = NearbySearchRadius.defaultRadius;

  bool _enabled = true;

  bool _loading = false;

  GeoPoint? _location;

  int _requestRevision = 0;

  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _champagne = Color(0xFFE8D5AE);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  final List<Room> _properties = [
    Room(
      id: 'preview-1',
      title: 'Emerald Boarding House',
      type: 'Boarding House',
      location: 'Sample Address',
      city: 'Oroquieta City',
      price: 2500,
      ownerId: 'preview-owner',
      latitude: 8.4890,
      longitude: 123.8078,
      isPublished: true,
      ownerVerified: true,
      slotsAvailable: 3,
      totalSlots: 5,
    ),

    Room(
      id: 'preview-2',
      title: 'Golden Residence',
      type: 'Private Room',
      location: 'Sample Address',
      city: 'Oroquieta City',
      price: 3500,
      ownerId: 'preview-owner',
      latitude: 8.4930,
      longitude: 123.8100,
      isPublished: true,
      ownerVerified: true,
      slotsAvailable: 2,
      totalSlots: 4,
    ),

    Room(
      id: 'preview-3',
      title: 'Forest Haven',
      type: 'Apartment',
      location: 'Sample Address',
      city: 'Oroquieta City',
      price: 5000,
      ownerId: 'preview-owner',
      latitude: 8.5100,
      longitude: 123.8078,
      isPublished: true,
      ownerVerified: true,
      slotsAvailable: 1,
      totalSlots: 3,
    ),

    Room(
      id: 'preview-4',
      title: 'Ivory Residences',
      type: 'Apartment',
      location: 'Sample Address',
      city: 'Oroquieta City',
      price: 6500,
      ownerId: 'preview-owner',
      latitude: 8.5250,
      longitude: 123.8078,
      isPublished: true,
      ownerVerified: true,
      slotsAvailable: 2,
      totalSlots: 5,
    ),
  ];

  Future<void> _requestPreviewLocation() async {
    if (_loading || !_enabled) {
      return;
    }

    final revision = ++_requestRevision;

    setState(() {
      _loading = true;
    });

    await Future<void>.delayed(const Duration(milliseconds: 700));

    if (!mounted || revision != _requestRevision) {
      return;
    }

    setState(() {
      // Fictional preview location.
      // This does not access the device GPS.
      _location = const GeoPoint(latitude: 8.4859, longitude: 123.8078);

      _loading = false;
    });
  }

  void _clearLocation() {
    _requestRevision++;

    setState(() {
      _location = null;
      _loading = false;

      _sortOption = _sortOption.resolve(hasLocation: false);
    });
  }

  void _changeEnabled(bool value) {
    _requestRevision++;

    setState(() {
      _enabled = value;
      _loading = false;

      if (!value) {
        _location = null;

        _sortOption = _sortOption.resolve(hasLocation: false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final location = _location;

    final hasLocation = _enabled && location != null && location.hasLocation;

    final effectiveSort = _sortOption.resolve(hasLocation: hasLocation);

    final nearby = location == null || !hasLocation
        ? null
        : _sortService.sortNearbyProperties(
            properties: _service.findNearby(
              origin: location,
              properties: _properties,
              radiusMeters: _radius.meters,
            ),
            option: effectiveSort,
          );

    final sortedProperties = _sortService.sortProperties(
      properties: _properties,
      option: effectiveSort,
      origin: hasLocation ? location : null,
    );

    return Scaffold(
      backgroundColor: _midnight,
      appBar: AppBar(
        backgroundColor: _midnight,
        title: const Text(
          'VRent Nearby Preview',
          style: TextStyle(color: _gold),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'LOCATION-BASED DISCOVERY',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Closer to what matters.',
                  style: TextStyle(
                    color: _ivory,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 10),

                const Text(
                  'Discover nearby properties '
                  'within Oroquieta City.',
                  style: TextStyle(color: _sage, height: 1.6),
                ),

                const SizedBox(height: 24),

                NearbySearchPanel(
                  enabled: _enabled,
                  hasLocation: location != null,
                  loading: _loading,
                  radius: _radius,
                  propertyCount: nearby?.length,
                  locationLabel: 'Simulated location',
                  onEnabledChanged: _changeEnabled,
                  onRadiusChanged: (radius) {
                    setState(() {
                      _radius = radius;
                    });
                  },
                  onRequestLocation: () {
                    _requestPreviewLocation();
                  },
                  onClearLocation: _clearLocation,
                ),

                const SizedBox(height: 16),

                PropertySortSelector(
                  selectedOption: effectiveSort,
                  hasLocation: hasLocation,
                  enabled: !_loading,
                  onChanged: (option) {
                    setState(() {
                      _sortOption = option;
                    });
                  },
                ),

                const SizedBox(height: 24),

                if (_enabled && nearby != null) ...[
                  const Text(
                    'NEARBY PROPERTIES',
                    style: TextStyle(
                      color: _gold,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4,
                    ),
                  ),

                  const SizedBox(height: 14),

                  ...nearby.map(
                    (item) => _propertyCard(item.room, item.formattedDistance),
                  ),
                ],

                if (!_enabled)
                  ...sortedProperties.map((room) => _propertyCard(room, null)),

                const SizedBox(height: 20),

                const Text(
                  'Development preview only. '
                  'All properties and coordinates are '
                  'sample data. No GPS or Firebase '
                  'requests are made.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _propertyCard(Room room, String? distance) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 55,
            height: 55,
            decoration: BoxDecoration(
              color: _midnight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.apartment_rounded, color: _gold, size: 28),
          ),

          const SizedBox(width: 13),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room.type.toUpperCase(),
                  style: const TextStyle(
                    color: _gold,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  room.title,
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  '\u20B1${room.price.toStringAsFixed(0)}'
                  ' / month',
                  style: const TextStyle(
                    color: _champagne,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),

          if (distance != null) ...[
            const SizedBox(width: 8),

            Column(
              children: [
                const Icon(Icons.location_on_outlined, color: _gold, size: 20),

                const SizedBox(height: 5),

                Text(
                  distance,
                  style: const TextStyle(
                    color: Color(0xFF55C995),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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
