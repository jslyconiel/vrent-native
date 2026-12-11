import 'package:material_ui/material_ui.dart';

import '../models/neighborhood_category.dart';
import '../models/neighborhood_establishment.dart';

class NeighborhoodEstablishmentCard extends StatelessWidget {
  final NearbyEstablishment item;

  const NeighborhoodEstablishmentCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final entry = item.establishment;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF193D31),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF29483C)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFF102E25),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              entry.category.icon,
              color: const Color(0xFFC6A15B),
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.name,
                  style: const TextStyle(
                    color: Color(0xFFF5F1E8),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  entry.categoryLabel,
                  style: const TextStyle(
                    color: Color(0xFFC6A15B),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  entry.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFA9BFB1),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${item.formattedDistance} away',
                  style: const TextStyle(
                    color: Color(0xFF55C995),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.verified_outlined,
            color: Color(0xFFC6A15B),
            size: 20,
          ),
        ],
      ),
    );
  }
}
