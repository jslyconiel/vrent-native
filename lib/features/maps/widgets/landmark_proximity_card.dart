import 'package:material_ui/material_ui.dart';

import '../models/nearby_landmark.dart';
import '../models/landmark_proximity.dart';

class LandmarkProximityCard extends StatelessWidget {
  const LandmarkProximityCard({super.key, required this.proximity, this.onTap});

  final LandmarkProximity proximity;
  final VoidCallback? onTap;

  static const Color _forest = Color(0xFF102E25);
  static const Color _elevated = Color(0xFF193D31);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _ivory = Color(0xFFF5F1E8);
  static const Color _sage = Color(0xFFA9BFB1);
  static const Color _border = Color(0xFF29483C);
  static const Color _success = Color(0xFF55C995);

  IconData get _icon {
    switch (proximity.landmark.category) {
      case LandmarkCategory.university:
      case LandmarkCategory.school:
        return Icons.school_outlined;

      case LandmarkCategory.hospital:
        return Icons.local_hospital_outlined;

      case LandmarkCategory.shopping:
        return Icons.shopping_bag_outlined;

      case LandmarkCategory.transportation:
        return Icons.directions_bus_outlined;

      case LandmarkCategory.government:
        return Icons.account_balance_outlined;

      case LandmarkCategory.workplace:
        return Icons.work_outline;

      case LandmarkCategory.other:
        return Icons.location_on_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final landmark = proximity.landmark;

    return Material(
      color: _forest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _elevated,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_icon, color: _gold, size: 24),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      landmark.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ivory,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      landmark.category.label,
                      style: const TextStyle(color: _sage, fontSize: 12),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      proximity.proximityLabel,
                      style: TextStyle(
                        color: proximity.isNearby ? _success : _sage,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    proximity.formattedDistance,
                    style: const TextStyle(
                      color: _gold,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),

                  const SizedBox(height: 4),

                  const Text(
                    'Straight-line',
                    style: TextStyle(color: _sage, fontSize: 10),
                  ),
                ],
              ),

              if (onTap != null) ...[
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right, color: _sage),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
