import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/maps/screens/location_preview_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const VRentLocationPreviewApp());
}

class VRentLocationPreviewApp extends StatelessWidget {
  const VRentLocationPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VRent Location Preview',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const LocationPreviewScreen(),
    );
  }
}
