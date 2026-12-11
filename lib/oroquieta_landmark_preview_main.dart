import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/maps/widgets/landmark_selector.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const OroquietaLandmarkPreviewApp());
}

class OroquietaLandmarkPreviewApp extends StatelessWidget {
  const OroquietaLandmarkPreviewApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VRent Oroquieta',
      theme: AppTheme.dark,
      home: Scaffold(
        backgroundColor: const Color(0xFF081F19),
        appBar: AppBar(title: const Text('Oroquieta Destinations')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 750),
                child: LandmarkSelector(
                  verifiedOnly: false,
                  onSelected: (entry) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
