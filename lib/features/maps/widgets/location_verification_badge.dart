import 'package:material_ui/material_ui.dart';

import '../models/location_verification_status.dart';

class LocationVerificationBadge extends StatelessWidget {
  const LocationVerificationBadge({super.key, required this.status});

  final LocationVerificationStatus status;

  Color get _color {
    switch (status) {
      case LocationVerificationStatus.verified:
        return const Color(0xFF55C995);

      case LocationVerificationStatus.notVerified:
      case LocationVerificationStatus.outdated:
        return const Color(0xFFE6B85C);

      case LocationVerificationStatus.unavailable:
      case LocationVerificationStatus.unknown:
        return const Color(0xFFA9BFB1);
    }
  }

  IconData get _icon {
    switch (status) {
      case LocationVerificationStatus.verified:
        return Icons.verified_outlined;

      case LocationVerificationStatus.notVerified:
        return Icons.location_on_outlined;

      case LocationVerificationStatus.outdated:
        return Icons.refresh_rounded;

      case LocationVerificationStatus.unavailable:
        return Icons.shield_outlined;

      case LocationVerificationStatus.unknown:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, color: _color, size: 16),
          const SizedBox(width: 7),
          Flexible(
            child: Text(
              status.label,
              style: TextStyle(
                color: _color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
