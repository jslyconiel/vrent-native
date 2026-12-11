import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/map_config.dart';
import '../models/geo_point.dart';
import '../services/distance_service.dart';
import '../widgets/vrent_map.dart';

class MapPreviewScreen extends StatefulWidget {
  const MapPreviewScreen({super.key});

  @override
  State<MapPreviewScreen> createState() => _MapPreviewScreenState();
}

class _MapPreviewScreenState extends State<MapPreviewScreen> {
  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  final DistanceService _distanceService = const DistanceService();

  LatLng _selectedPoint = MapConfig.defaultCenter;

  double _radiusKm = MapConfig.defaultSearchRadiusKm;

  void _selectPoint(LatLng coordinates) {
    setState(() {
      _selectedPoint = coordinates;
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = GeoPoint.fromLatLng(_selectedPoint);

    final origin = GeoPoint.fromLatLng(MapConfig.defaultCenter);

    final meters = _distanceService.distanceInMeters(
      origin: origin,
      destination: selected,
    );

    return Scaffold(
      backgroundColor: _midnight,
      appBar: AppBar(
        backgroundColor: _midnight,
        foregroundColor: _ivory,
        title: const Text('Map Explorer'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'VRENT LOCATION SERVICES',
                    style: TextStyle(
                      color: _gold,
                      fontSize: 11,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'Discover your surroundings.',
                    style: TextStyle(
                      color: _ivory,
                      fontSize: 30,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Tap anywhere on the map '
                    'to select a location.',
                    style: TextStyle(color: _sage, fontSize: 14),
                  ),

                  const SizedBox(height: 24),

                  SizedBox(
                    height: 430,
                    width: double.infinity,
                    child: VRentMap(
                      initialCenter: MapConfig.defaultCenter,
                      onMapTap: _selectPoint,
                      circles: [
                        CircleMarker(
                          point: _selectedPoint,
                          radius: _radiusKm * 1000,
                          useRadiusInMeter: true,
                          color: _gold.withValues(alpha: 0.12),
                          borderColor: _gold,
                          borderStrokeWidth: 2,
                        ),
                      ],
                      markers: [
                        Marker(
                          point: _selectedPoint,
                          width: 50,
                          height: 50,
                          child: const Icon(
                            Icons.location_on,
                            color: _gold,
                            size: 46,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _forest,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFF29483C)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Selected location',
                          style: TextStyle(
                            color: _ivory,
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        const SizedBox(height: 14),

                        _informationRow(
                          'Latitude',
                          selected.latitude.toStringAsFixed(6),
                        ),

                        _informationRow(
                          'Longitude',
                          selected.longitude.toStringAsFixed(6),
                        ),

                        _informationRow(
                          'Straight-line distance '
                          'from default center',
                          _distanceService.formatDistance(meters),
                        ),

                        const Divider(color: Color(0xFF29483C), height: 30),

                        Text(
                          'Search radius: '
                          '${_radiusKm.toStringAsFixed(1)} km',
                          style: const TextStyle(
                            color: _gold,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        Slider(
                          value: _radiusKm,
                          min: MapConfig.minimumSearchRadiusKm,
                          max: MapConfig.maximumSearchRadiusKm,
                          divisions: 49,
                          activeColor: _gold,
                          label: '${_radiusKm.toStringAsFixed(1)} km',
                          onChanged: (value) {
                            setState(() {
                              _radiusKm = value;
                            });
                          },
                        ),

                        const Text(
                          'Development preview only. '
                          'No GPS location is collected '
                          'and no property records are '
                          'modified.',
                          style: TextStyle(color: _sage, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _informationRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: _sage)),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: const TextStyle(color: _ivory, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
