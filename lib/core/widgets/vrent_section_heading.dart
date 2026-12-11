import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentSectionHeading extends StatelessWidget {
  const VRentSectionHeading({
    super.key,
    required this.title,
    this.eyebrow,
    this.subtitle,
  });

  final String title;
  final String? eyebrow;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null && eyebrow!.isNotEmpty) ...[
          Text(eyebrow!.toUpperCase(), style: VRentDesign.eyebrowStyle),
          const SizedBox(height: VRentDesign.spaceSm),
        ],
        Text(title, style: VRentDesign.headingStyle),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          const SizedBox(height: VRentDesign.spaceSm),
          Text(subtitle!, style: VRentDesign.captionStyle),
        ],
      ],
    );
  }
}
