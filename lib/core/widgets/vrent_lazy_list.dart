import 'package:material_ui/material_ui.dart';

import '../performance/performance_config.dart';

class VRentLazyList extends StatelessWidget {
  const VRentLazyList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.controller,
    this.padding = const EdgeInsets.all(16),
    this.spacing = 12,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ScrollController? controller;
  final EdgeInsetsGeometry padding;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      controller: controller,
      padding: padding,
      itemCount: itemCount,
      scrollCacheExtent: ScrollCacheExtent.pixels(
        PerformanceConfig.listCacheExtent,
      ),
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: true,
      itemBuilder: itemBuilder,
      separatorBuilder: (context, index) => SizedBox(height: spacing),
    );
  }
}
