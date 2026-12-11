import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/map_config.dart';
import '../models/geo_point.dart';
import '../models/property_location_selection.dart';
import '../models/location_status.dart';
import '../services/location_controller.dart';
import '../widgets/current_location_button.dart';
import '../widgets/location_status_panel.dart';
import '../widgets/vrent_map.dart';

class PropertyLocationPickerScreen extends StatefulWidget {
  const PropertyLocationPickerScreen({super.key, this.initialLocation});

  final GeoPoint? initialLocation;

  @override
  State<PropertyLocationPickerScreen> createState() =>
      _PropertyLocationPickerScreenState();
}

class _PropertyLocationPickerScreenState
    extends State<PropertyLocationPickerScreen> {
  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  static const Color _success = Color(0xFF55C995);

  static const Color _warning = Color(0xFFE6B85C);

  final MapController _mapController = MapController();

  final LocationController _locationController = LocationController();

  PropertyLocationSelection? _selection;

  late final LatLng _initialCenter;

  late final double _initialZoom;

  int _selectionRevision = 0;

  @override
  void initState() {
    super.initState();

    final existing = widget.initialLocation;

    if (existing != null && existing.hasLocation) {
      _selection = PropertyLocationSelection(
        point: existing,
        source: PropertyLocationSource.existing,
      );

      _initialCenter = existing.toLatLng();

      _initialZoom = MapConfig.propertyZoom;
    } else {
      _initialCenter = MapConfig.defaultCenter;

      _initialZoom = MapConfig.defaultZoom;
    }
  }

  bool get _canConfirm => _selection?.isValid ?? false;

  void _selectManualLocation(LatLng coordinates) {
    final point = GeoPoint.fromLatLng(coordinates);

    if (!point.hasLocation) {
      return;
    }

    _selectionRevision++;

    _locationController.clearLocation();

    setState(() {
      _selection = PropertyLocationSelection(
        point: point,
        source: PropertyLocationSource.manual,
      );
    });
  }

  Future<void> _useCurrentLocation() async {
    if (_locationController.isLoading) {
      return;
    }

    final revision = ++_selectionRevision;

    await _locationController.requestLocation();

    if (!mounted || revision != _selectionRevision) {
      return;
    }

    final location = _locationController.location;

    if (!_locationController.hasLocation ||
        location == null ||
        !location.point.hasLocation) {
      return;
    }

    setState(() {
      _selection = PropertyLocationSelection(
        point: location.point,
        source: PropertyLocationSource.gps,
        accuracyMeters: location.accuracyMeters,
      );
    });

    _mapController.move(location.point.toLatLng(), MapConfig.propertyZoom);
  }

  Future<void> _openSettings() async {
    final opened = await _locationController.openSettings();

    if (!mounted || opened) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Enable location access in your '
          'device or browser settings.',
        ),
      ),
    );
  }

  void _clearSelection() {
    _selectionRevision++;

    _locationController.clearLocation();

    setState(() {
      _selection = null;
    });
  }

  void _confirmLocation() {
    final selection = _selection;

    if (selection == null || !selection.isValid) {
      return;
    }

    Navigator.of(context).pop(selection);
  }

  @override
  void dispose() {
    _selectionRevision++;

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
        title: const Text('Property Location'),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _locationController,
          builder: (context, _) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final mapHeight = constraints.maxWidth >= 900 ? 480.0 : 350.0;

                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeader(),

                          const SizedBox(height: 24),

                          _buildMap(mapHeight),

                          const SizedBox(height: 12),

                          const Text(
                            'Tap anywhere on the map '
                            'to place or move your '
                            'property marker.',
                            style: TextStyle(color: _sage, fontSize: 12),
                          ),

                          const SizedBox(height: 20),

                          CurrentLocationButton(
                            loading: _locationController.isLoading,
                            onPressed: _useCurrentLocation,
                          ),

                          if (_locationController.status !=
                                  LocationStatus.idle &&
                              !_locationController.hasLocation) ...[
                            const SizedBox(height: 16),
                            LocationStatusPanel(
                              result: _locationController.result,
                              onRetry: _useCurrentLocation,
                              onOpenSettings: _openSettings,
                            ),
                          ],

                          const SizedBox(height: 20),

                          _buildSelectionPanel(),

                          const SizedBox(height: 20),

                          _buildPrivacyNotice(),

                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: _forest,
            border: Border(top: BorderSide(color: _border)),
          ),
          child: SizedBox(
            height: 54,
            child: ElevatedButton.icon(
              onPressed: _canConfirm ? _confirmLocation : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _gold,
                foregroundColor: _midnight,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline),
              label: const Text(
                'Confirm property location',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PROPERTY LOCATION',
          style: TextStyle(
            color: _gold,
            fontSize: 11,
            letterSpacing: 2,
            fontWeight: FontWeight.w700,
          ),
        ),

        SizedBox(height: 10),

        Text(
          'Where is your property?',
          style: TextStyle(
            color: _ivory,
            fontSize: 30,
            fontWeight: FontWeight.w500,
          ),
        ),

        SizedBox(height: 8),

        Text(
          'Place the marker at the actual '
          'location of your boarding house '
          'or rental property.',
          style: TextStyle(color: _sage, height: 1.5),
        ),
      ],
    );
  }

  Widget _buildMap(double height) {
    final selection = _selection;

    final point = selection?.point.toLatLng();

    final accuracy = selection?.accuracyMeters;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: VRentMap(
        controller: _mapController,
        initialCenter: _initialCenter,
        initialZoom: _initialZoom,
        onMapTap: _selectManualLocation,
        circles: [
          if (point != null && accuracy != null && accuracy > 0)
            CircleMarker(
              point: point,
              radius: accuracy,
              useRadiusInMeter: true,
              color: _gold.withValues(alpha: 0.15),
              borderColor: _gold,
              borderStrokeWidth: 2,
            ),
        ],
        markers: [
          if (point != null)
            Marker(
              point: point,
              width: 60,
              height: 60,
              alignment: Alignment.topCenter,
              child: const Icon(
                Icons.location_on,
                color: _gold,
                size: 52,
                shadows: [
                  Shadow(
                    color: Colors.black54,
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSelectionPanel() {
    final selection = _selection;

    if (selection == null) {
      return _panel(
        child: const Column(
          children: [
            Icon(Icons.pin_drop_outlined, color: _gold, size: 38),

            SizedBox(height: 12),

            Text(
              'No location selected',
              style: TextStyle(
                color: _ivory,
                fontSize: 17,
                fontWeight: FontWeight.w600,
              ),
            ),

            SizedBox(height: 8),

            Text(
              'Tap the map or use your current '
              'location to place a property pin.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _sage),
            ),
          ],
        ),
      );
    }

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_outline, color: _success),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Property location selected',
                  style: TextStyle(
                    color: _ivory,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

              IconButton(
                tooltip: 'Clear location',
                onPressed: _clearSelection,
                icon: const Icon(Icons.close, color: _sage),
              ),
            ],
          ),

          const Divider(color: _border, height: 28),

          _detail('Latitude', selection.latitude.toStringAsFixed(6)),

          _detail('Longitude', selection.longitude.toStringAsFixed(6)),

          _detail('Location source', selection.sourceLabel),

          if (selection.accuracyMeters != null)
            _detail(
              'Estimated accuracy',
              '±${selection.accuracyMeters!.round()} m',
            ),

          if (selection.requiresAccuracyWarning) ...[
            const SizedBox(height: 14),

            const Text(
              'GPS accuracy is low. Adjust the '
              'marker manually before confirming.',
              style: TextStyle(color: _warning, fontSize: 12, height: 1.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPrivacyNotice() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, color: _gold, size: 20),

        SizedBox(width: 10),

        Expanded(
          child: Text(
            'Only pin the rental property itself. '
            'Its location may be visible to renters '
            'when the listing is published. '
            'Confirming this selection does not '
            'publish or save the property yet.',
            style: TextStyle(color: _sage, fontSize: 12, height: 1.5),
          ),
        ),
      ],
    );
  }

  Widget _detail(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: _sage)),
          ),

          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _ivory,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border),
      ),
      child: child,
    );
  }
}
