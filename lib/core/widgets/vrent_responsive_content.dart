import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentResponsiveContent extends StatelessWidget {
  const VRentResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = VRentDesign.maxContentWidth,
    this.usePadding = true,
  });

  final Widget child;
  final double maxWidth;
  final bool usePadding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        final padding = usePadding ? VRentDesign.horizontalPadding(width) : 0.0;

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: padding),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
