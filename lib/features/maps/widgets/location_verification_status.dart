import 'package:material_ui/material_ui.dart';

import '../data/oroquieta_city_boundary.dart';
import '../models/geo_point.dart';
import '../services/city_boundary_validator.dart';

class LocationVerificationStatus extends StatelessWidget {
  const LocationVerificationStatus({super.key, required this.point});

  final GeoPoint? point;

  static const Color _forest = Color(0xFF102E25);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _success = Color(0xFF55C995);
  static const Color _warning = Color(0xFFE6B85C);
  static const Color _danger = Color(0xFFE57373);

  @override
  Widget build(BuildContext context) {
    final location = point;

    if (location == null || !location.hasLocation) {
      return _buildStatus(
        icon: Icons.location_off_outlined,
        color: _sage,
        title: 'Location not selected',
        message: 'Add your property pin to continue.',
      );
    }

    final status = OroquietaCityBoundary.validate(location);

    switch (status) {
      case CityBoundaryStatus.inside:
        return _buildStatus(
          icon: Icons.verified_outlined,
          color: _success,
          title: 'Location verified',
          message: 'The property is within Oroquieta City.',
        );

      case CityBoundaryStatus.outside:
        return _buildStatus(
          icon: Icons.location_off_outlined,
          color: _danger,
          title: 'Outside service area',
          message: 'VRent only supports Oroquieta City.',
        );

      case CityBoundaryStatus.invalidCoordinates:
        return _buildStatus(
          icon: Icons.error_outline,
          color: _danger,
          title: 'Invalid coordinates',
          message: 'Select another location.',
        );

      case CityBoundaryStatus.boundaryUnavailable:
        return _buildStatus(
          icon: Icons.pending_outlined,
          color: _warning,
          title: 'Location verification pending',
          message:
              'Your map pin is selected, but its city '
              'boundary has not been verified.',
        );
    }
  }

  Widget _buildStatus({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: const TextStyle(
                    color: _sage,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
