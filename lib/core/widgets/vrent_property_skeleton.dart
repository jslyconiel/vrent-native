import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentPropertySkeleton extends StatelessWidget {
  const VRentPropertySkeleton({super.key});

  Widget _block({required double height, double? width}) {
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: VRentDesign.border,
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading property',
      child: ExcludeSemantics(
        child: Container(
          decoration: VRentDesign.panelDecoration(),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _block(height: 160, width: double.infinity),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _block(height: 20, width: 180),
                    const SizedBox(height: 12),
                    _block(height: 14, width: 130),
                    const SizedBox(height: 16),
                    _block(height: 24, width: 100),
                    const SizedBox(height: 12),
                    _block(height: 12, width: double.infinity),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
