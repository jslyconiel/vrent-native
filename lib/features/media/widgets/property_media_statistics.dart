import 'package:material_ui/material_ui.dart';

import '../models/property_media_collection.dart';

class PropertyMediaStatistics extends StatelessWidget {
  final PropertyMediaCollection collection;

  const PropertyMediaStatistics({super.key, required this.collection});

  static const Color _forest = Color(0xFF102E25);

  static const Color _gold = Color(0xFFC6A15B);

  static const Color _ivory = Color(0xFFF5F1E8);

  static const Color _sage = Color(0xFFA9BFB1);

  static const Color _border = Color(0xFF29483C);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 4 : 2;

        return GridView.count(
          crossAxisCount: columns,

          shrinkWrap: true,

          physics: const NeverScrollableScrollPhysics(),

          crossAxisSpacing: 12,

          mainAxisSpacing: 12,

          mainAxisExtent: 145,

          children: [
            _statCard(
              icon: Icons.photo_library_outlined,
              title: 'Photographs',
              value: '${collection.readyPhotographs.length}',
              subtitle: 'Ready photographs',
            ),

            _statCard(
              icon: Icons.videocam_outlined,
              title: 'Walkthroughs',
              value: '${collection.readyVideos.length}',
              subtitle: 'Ready videos',
            ),

            _statCard(
              icon: Icons.panorama_outlined,
              title: '360° Tours',
              value: '${collection.readyPanoramas.length}',
              subtitle: 'Ready panoramas',
            ),

            _statCard(
              icon: Icons.cloud_outlined,
              title: 'Media size',
              value: collection.formattedReadySize,
              subtitle: 'Finalized files',
            ),
          ],
        );
      },
    );
  }

  Widget _statCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),

      decoration: BoxDecoration(
        color: _forest,

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: _border),
      ),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: _gold, size: 22),

          const Spacer(),

          Text(
            value,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: const TextStyle(
              color: _ivory,
              fontSize: 23,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            title,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: const TextStyle(
              color: _gold,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            subtitle,

            maxLines: 1,

            overflow: TextOverflow.ellipsis,

            style: const TextStyle(color: _sage, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
