import 'package:material_ui/material_ui.dart';

import '../theme/vrent_design.dart';

class VRentLoadingState extends StatelessWidget {
  const VRentLoadingState({super.key, this.message = 'Loading...'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(
                color: VRentDesign.gold,
                strokeWidth: 2.5,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: VRentDesign.bodyStyle.copyWith(color: VRentDesign.sage),
            ),
          ],
        ),
      ),
    );
  }
}
