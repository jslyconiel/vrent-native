import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentPropertyGrid extends StatelessWidget {
  const VRentPropertyGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.shrinkWrap = false,
    this.physics,
    this.controller,
    this.padding = const EdgeInsets.all(16),
    this.cardHeight = 360,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final ScrollController? controller;
  final EdgeInsetsGeometry padding;
  final double cardHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;

        return GridView.builder(
          controller: controller,
          shrinkWrap: shrinkWrap,
          physics: physics,
          padding: padding,
          itemCount: itemCount,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: VRentDesign.propertyColumns(width),
            crossAxisSpacing: VRentDesign.spaceLg,
            mainAxisSpacing: VRentDesign.spaceLg,
            mainAxisExtent: cardHeight,
          ),
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}
