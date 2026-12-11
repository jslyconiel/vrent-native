import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentPremiumPanel extends StatelessWidget {
  const VRentPremiumPanel({
    super.key,
    required this.child,
    this.highlighted = false,
    this.padding = const EdgeInsets.all(VRentDesign.spaceLg),
  });

  final Widget child;
  final bool highlighted;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: VRentDesign.panelDecoration(highlighted: highlighted),
      child: child,
    );
  }
}
