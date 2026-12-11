import 'package:material_ui/material_ui.dart';

import '../models/nearby_search_radius.dart';
import 'nearby_radius_selector.dart';

class NearbySearchPanel extends StatelessWidget {
  final bool enabled;

  final bool hasLocation;

  final bool loading;

  final NearbySearchRadius radius;

  final int? propertyCount;

  final String locationLabel;

  final String? errorMessage;

  final ValueChanged<bool> onEnabledChanged;

  final ValueChanged<NearbySearchRadius> onRadiusChanged;

  final VoidCallback onRequestLocation;

  final VoidCallback? onClearLocation;

  const NearbySearchPanel({
    super.key,
    required this.enabled,
    required this.hasLocation,
    required this.radius,
    required this.onEnabledChanged,
    required this.onRadiusChanged,
    required this.onRequestLocation,
    this.loading = false,
    this.propertyCount,
    this.locationLabel = 'Current location',
    this.errorMessage,
    this.onClearLocation,
  });

  static const Color _midnight = Color(0xFF081F19);

  static const Color _forest = Color(0xFF102E25);

  static const Color _elevated = Color(0xFF193D31);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _champagne = Color(0xFFE8D5AE);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  static const Color _success = Color(0xFF55C995);

  static const Color _danger = Color(0xFFE57373);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _forest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(),

          if (enabled) ...[
            const SizedBox(height: 18),

            const Divider(color: _border),

            const SizedBox(height: 12),

            _locationStatus(),

            const SizedBox(height: 14),

            _locationButton(),

            if (errorMessage != null && errorMessage!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),

              _errorPanel(),
            ],

            const SizedBox(height: 22),

            NearbyRadiusSelector(
              selectedRadius: radius,
              enabled: hasLocation && !loading,
              onChanged: onRadiusChanged,
            ),

            const SizedBox(height: 18),

            _resultPanel(),

            const SizedBox(height: 16),

            _privacyNotice(),
          ] else ...[
            const SizedBox(height: 12),

            const Text(
              'Nearby filtering is turned off. '
              'Enable it to discover properties '
              'around your selected location.',
              style: TextStyle(color: _sage, fontSize: 12, height: 1.6),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // HEADER
  // ==========================================

  Widget _header() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: _elevated,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(Icons.radar_rounded, color: _gold, size: 25),
        ),

        const SizedBox(width: 12),

        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nearby properties',
                style: TextStyle(
                  color: _ivory,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),

              SizedBox(height: 4),

              Text(
                'Find your ideal location',
                style: TextStyle(color: _sage, fontSize: 11),
              ),
            ],
          ),
        ),

        Switch(
          value: enabled,
          onChanged: onEnabledChanged,
          activeThumbColor: _gold,
        ),
      ],
    );
  }

  // ==========================================
  // LOCATION STATUS
  // ==========================================

  Widget _locationStatus() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _midnight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Icon(
            hasLocation
                ? Icons.location_on_rounded
                : Icons.location_off_outlined,
            color: hasLocation ? _gold : _sage,
            size: 25,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasLocation ? locationLabel : 'No location selected',
                  style: const TextStyle(
                    color: _ivory,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  hasLocation
                      ? 'Search area: Oroquieta City'
                      : 'Select your current location '
                            'to find nearby properties.',
                  style: const TextStyle(
                    color: _sage,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),

          if (hasLocation && !loading)
            const Icon(Icons.check_circle_rounded, color: _success, size: 20),
        ],
      ),
    );
  }

  // ==========================================
  // LOCATION BUTTON
  // ==========================================

  Widget _locationButton() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: loading ? null : onRequestLocation,
          style: OutlinedButton.styleFrom(
            foregroundColor: _gold,
            side: const BorderSide(color: _gold),
            padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: _gold,
                    strokeWidth: 2,
                  ),
                )
              else
                const Icon(Icons.my_location_rounded, size: 19),

              const SizedBox(width: 9),

              Flexible(
                child: Text(
                  loading
                      ? 'Getting your location...'
                      : hasLocation
                      ? 'Refresh current location'
                      : 'Use my current location',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ),

        if (hasLocation && onClearLocation != null && !loading)
          TextButton(
            onPressed: onClearLocation,
            child: const Text(
              'Clear selected location',
              style: TextStyle(color: _sage, fontSize: 11),
            ),
          ),
      ],
    );
  }

  // ==========================================
  // ERROR PANEL
  // ==========================================

  Widget _errorPanel() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF352727),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _danger),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: _danger, size: 19),

          const SizedBox(width: 9),

          Expanded(
            child: Text(
              errorMessage!,
              style: const TextStyle(color: _danger, fontSize: 12, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // RESULT COUNT
  // ==========================================

  Widget _resultPanel() {
    final count = propertyCount;

    String title;

    String subtitle;

    if (loading) {
      title = 'Updating location';
      subtitle = 'Please wait a moment.';
    } else if (!hasLocation) {
      title = 'Location required';
      subtitle = 'Select a location to begin searching.';
    } else if (count == null) {
      title = 'Searching nearby';
      subtitle = 'Calculating nearby properties.';
    } else if (count == 0) {
      title = 'No nearby properties';
      subtitle = 'Try increasing your search radius.';
    } else {
      title = count == 1 ? '1 property nearby' : '$count properties nearby';

      subtitle =
          'Within ${radius.label} '
          'of your selected location.';
    }

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _elevated,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          const Icon(Icons.apartment_rounded, color: _gold, size: 29),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _champagne,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 5),

                Text(
                  subtitle,
                  style: const TextStyle(
                    color: _sage,
                    fontSize: 11,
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

  // ==========================================
  // PRIVACY NOTICE
  // ==========================================

  Widget _privacyNotice() {
    return const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.shield_outlined, color: _sage, size: 17),

        SizedBox(width: 8),

        Expanded(
          child: Text(
            'Your selected location is used to '
            'calculate nearby property distances. '
            'VRent listings are limited to Oroquieta City.',
            style: TextStyle(color: _sage, fontSize: 11, height: 1.5),
          ),
        ),
      ],
    );
  }
}
