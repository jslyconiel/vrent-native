import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../config/map_config.dart';

class VRentMap extends StatefulWidget {
  const VRentMap({
    super.key,
    this.controller,
    this.initialCenter = MapConfig.defaultCenter,
    this.initialZoom = MapConfig.defaultZoom,
    this.markers = const [],
    this.circles = const [],
    this.polylines = const [],
    this.interactive = true,
    this.showZoomControls = true,
    this.onMapTap,
    this.onAttributionTap,
    this.borderRadius = 20,
  });

  final MapController? controller;

  final LatLng initialCenter;

  final double initialZoom;

  final List<Marker> markers;

  final List<CircleMarker> circles;

  final List<Polyline> polylines;

  final bool interactive;

  final bool showZoomControls;

  final ValueChanged<LatLng>? onMapTap;

  final VoidCallback? onAttributionTap;

  final double borderRadius;

  @override
  State<VRentMap> createState() => _VRentMapState();
}

class _VRentMapState extends State<VRentMap> {
  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  late final MapController _controller;

  late final bool _ownsController;

  bool _mapReady = false;

  @override
  void initState() {
    super.initState();

    _ownsController = widget.controller == null;

    _controller = widget.controller ?? MapController();
  }

  void _changeZoom(double amount) {
    if (!_mapReady || !widget.interactive) {
      return;
    }

    final camera = _controller.camera;

    final zoom = (camera.zoom + amount)
        .clamp(MapConfig.minimumZoom, MapConfig.maximumZoom)
        .toDouble();

    _controller.move(camera.center, zoom);
  }

  void _resetMap() {
    if (!_mapReady || !widget.interactive) {
      return;
    }

    _controller.move(
      widget.initialCenter,
      widget.initialZoom
          .clamp(MapConfig.minimumZoom, MapConfig.maximumZoom)
          .toDouble(),
    );
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }

    super.dispose();
  }

  Widget _control({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: _forest,
      borderRadius: BorderRadius.circular(12),
      elevation: 4,
      child: IconButton(
        tooltip: tooltip,
        onPressed: _mapReady ? onPressed : null,
        icon: Icon(icon, color: _gold, size: 21),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: widget.initialCenter,
              initialZoom: widget.initialZoom,
              minZoom: MapConfig.minimumZoom,
              maxZoom: MapConfig.maximumZoom,
              backgroundColor: const Color(0xFFE5E9E1),
              interactionOptions: InteractionOptions(
                flags: widget.interactive
                    ? InteractiveFlag.all & ~InteractiveFlag.rotate
                    : InteractiveFlag.none,
              ),
              onMapReady: () {
                if (!mounted) {
                  return;
                }

                setState(() {
                  _mapReady = true;
                });
              },
              onTap: widget.interactive
                  ? (_, coordinates) {
                      widget.onMapTap?.call(coordinates);
                    }
                  : null,
            ),
            children: [
              TileLayer(
                urlTemplate: MapConfig.tileUrl,
                userAgentPackageName: MapConfig.userAgentPackageName,
                maxNativeZoom: 19,
              ),

              if (widget.circles.isNotEmpty)
                CircleLayer(circles: widget.circles),

              if (widget.polylines.isNotEmpty)
                PolylineLayer(polylines: widget.polylines),

              if (widget.markers.isNotEmpty)
                MarkerLayer(markers: widget.markers),
            ],
          ),

          if (widget.interactive && widget.showZoomControls)
            Positioned(
              right: 12,
              bottom: 42,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _control(
                    icon: Icons.add,
                    tooltip: 'Zoom in',
                    onPressed: () {
                      _changeZoom(1);
                    },
                  ),
                  const SizedBox(height: 8),
                  _control(
                    icon: Icons.remove,
                    tooltip: 'Zoom out',
                    onPressed: () {
                      _changeZoom(-1);
                    },
                  ),
                  const SizedBox(height: 8),
                  _control(
                    icon: Icons.center_focus_strong,
                    tooltip: 'Reset map',
                    onPressed: _resetMap,
                  ),
                ],
              ),
            ),

          Positioned(
            right: 0,
            bottom: 0,
            child: Material(
              color: _forest,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(8),
              ),
              child: InkWell(
                onTap: widget.onAttributionTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Text(
                    MapConfig.attribution,
                    style: const TextStyle(
                      color: _ivory,
                      fontSize: 10,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
