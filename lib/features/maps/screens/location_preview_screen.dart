import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/map_config.dart';
import '../services/location_controller.dart';
import '../widgets/current_location_button.dart';
import '../widgets/location_status_panel.dart';
import '../widgets/vrent_map.dart';

class LocationPreviewScreen extends StatefulWidget {
  const LocationPreviewScreen({super.key});

  @override
  State<LocationPreviewScreen> createState() => _LocationPreviewScreenState();
}

class _LocationPreviewScreenState extends State<LocationPreviewScreen> {
  static const Color _midnight = Color(0xFF081F19);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  final LocationController _locationController = LocationController();

  final MapController _mapController = MapController();

  LatLng? _manualLocation;

  bool _manualMode = false;

  Future<void> _requestLocation() async {
    setState(() {
      _manualMode = false;
      _manualLocation = null;
    });

    await _locationController.requestLocation();

    if (!mounted || _manualMode) {
      return;
    }

    final location = _locationController.location;

    if (location != null && _locationController.hasLocation) {
      _mapController.move(location.point.toLatLng(), MapConfig.locationZoom);
    }
  }

  Future<void> _openSettings() async {
    final opened = await _locationController.openSettings();

    if (!mounted || opened) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Enable location access in your device '
          'or browser settings, then try again.',
        ),
      ),
    );
  }

  void _enableManualSelection() {
    _locationController.clearLocation();

    setState(() {
      _manualMode = true;
    });
  }

  void _selectManualLocation(LatLng coordinates) {
    if (!_manualMode) {
      return;
    }

    setState(() {
      _manualLocation = coordinates;
    });
  }

  @override
  void dispose() {
    _locationController.dispose();

    _mapController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _midnight,
      appBar: AppBar(
        backgroundColor: _midnight,
        foregroundColor: _ivory,
        title: const Text('Location Services'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _locationController,
          builder: (context, _) {
            final location = _locationController.location;

            final selectedPoint = _manualLocation ?? location?.point.toLatLng();

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1100),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'LOCATION DISCOVERY',
                        style: TextStyle(
                          color: _gold,
                          letterSpacing: 2,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'Find your place.',
                        style: TextStyle(
                          color: _ivory,
                          fontSize: 32,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const SizedBox(height: 8),

                      const Text(
                        'Use your current location '
                        'or select a point on the map.',
                        style: TextStyle(color: _sage),
                      ),

                      const SizedBox(height: 24),

                      CurrentLocationButton(
                        loading: _locationController.isLoading,
                        onPressed: _requestLocation,
                      ),

                      const SizedBox(height: 12),

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _enableManualSelection,
                          icon: const Icon(Icons.pin_drop_outlined),
                          label: const Text('Choose location manually'),
                        ),
                      ),

                      const SizedBox(height: 20),

                      if (_manualMode) ...[
                        const Text(
                          'Tap the map to select '
                          'your preferred location.',
                          style: TextStyle(color: _gold),
                        ),

                        const SizedBox(height: 12),
                      ],

                      SizedBox(
                        height: 420,
                        width: double.infinity,
                        child: VRentMap(
                          controller: _mapController,
                          initialCenter: MapConfig.defaultCenter,
                          onMapTap: _selectManualLocation,
                          circles: [
                            if (location != null &&
                                !_manualMode &&
                                location.accuracyMeters > 0)
                              CircleMarker(
                                point: location.point.toLatLng(),
                                radius: location.accuracyMeters,
                                useRadiusInMeter: true,
                                color: _gold.withValues(alpha: 0.15),
                                borderColor: _gold,
                                borderStrokeWidth: 2,
                              ),
                          ],
                          markers: [
                            if (selectedPoint != null)
                              Marker(
                                point: selectedPoint,
                                width: 50,
                                height: 50,
                                child: Icon(
                                  _manualMode
                                      ? Icons.location_on
                                      : Icons.my_location,
                                  color: _gold,
                                  size: 42,
                                ),
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      if (_manualMode && _manualLocation != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: const Color(0xFF102E25),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Manually selected location',
                                style: TextStyle(
                                  color: _gold,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),

                              const SizedBox(height: 12),

                              Text(
                                'Latitude: '
                                '${_manualLocation!.latitude.toStringAsFixed(6)}',
                                style: const TextStyle(color: _ivory),
                              ),

                              const SizedBox(height: 6),

                              Text(
                                'Longitude: '
                                '${_manualLocation!.longitude.toStringAsFixed(6)}',
                                style: const TextStyle(color: _ivory),
                              ),
                            ],
                          ),
                        )
                      else
                        LocationStatusPanel(
                          result: _locationController.result,
                          onRetry: _requestLocation,
                          onOpenSettings: _openSettings,
                          onManualSelection: _enableManualSelection,
                        ),

                      const SizedBox(height: 20),

                      const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.verified_user_outlined,
                            color: _gold,
                            size: 22,
                          ),

                          SizedBox(width: 10),

                          Expanded(
                            child: Text(
                              'Location is requested only '
                              'when you choose to use it. '
                              'This preview does not save '
                              'your GPS coordinates to '
                              'Firebase.',
                              style: TextStyle(
                                color: _sage,
                                fontSize: 12,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
