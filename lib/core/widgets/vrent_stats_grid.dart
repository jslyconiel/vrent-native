import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentStatsGrid extends StatelessWidget {
  const VRentStatsGrid({super.key, required this.children});

  final List<Widget> children;

  static int columnsForWidth(double width) {
    if (width >= 1200) return 4;
    if (width >= 800) return 3;
    if (width >= 360) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        final columns = columnsForWidth(width);
        const spacing = VRentDesign.spaceMd;

        final itemWidth = (width - spacing * (columns - 1)) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

class VRentStatCard extends StatelessWidget {
  const VRentStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.subtitle,
    this.accent = VRentDesign.gold,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final String? subtitle;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: VRentDesign.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(VRentDesign.radiusLg),
        side: const BorderSide(color: VRentDesign.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(VRentDesign.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: VRentDesign.forest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(height: 16),
              Text(
                value,
                style: VRentDesign.priceStyle.copyWith(color: accent),
              ),
              const SizedBox(height: 4),
              Text(label, style: VRentDesign.bodyStyle),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(subtitle!, style: VRentDesign.captionStyle),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
