import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/maps/models/geo_point.dart';
import 'features/maps/models/nearby_landmark.dart';
import 'features/maps/widgets/nearby_landmarks_section.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const LandmarkPreviewApp());
}

class LandmarkPreviewApp extends StatelessWidget {
  const LandmarkPreviewApp({super.key});

  static const propertyLocation = GeoPoint(
    latitude: 8.1456,
    longitude: 123.8444,
  );

  // Fictional destinations for development testing.
  // Do not use these as verified production locations.

  static const landmarks = [
    NearbyLandmark(
      id: 'demo-university-1',
      name: 'Sample University A',
      category: LandmarkCategory.university,
      point: GeoPoint(latitude: 8.1490, longitude: 123.8444),
    ),

    NearbyLandmark(
      id: 'demo-university-2',
      name: 'Sample University B',
      category: LandmarkCategory.university,
      point: GeoPoint(latitude: 8.1550, longitude: 123.8450),
    ),

    NearbyLandmark(
      id: 'demo-shopping',
      name: 'Sample Shopping Center',
      category: LandmarkCategory.shopping,
      point: GeoPoint(latitude: 8.1410, longitude: 123.8420),
    ),

    NearbyLandmark(
      id: 'demo-hospital',
      name: 'Sample Medical Center',
      category: LandmarkCategory.hospital,
      point: GeoPoint(latitude: 8.1520, longitude: 123.8500),
    ),

    NearbyLandmark(
      id: 'demo-terminal',
      name: 'Sample Transport Terminal',
      category: LandmarkCategory.transportation,
      point: GeoPoint(latitude: 8.1350, longitude: 123.8400),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VRent Landmark Preview',
      theme: AppTheme.dark,
      home: Scaffold(
        backgroundColor: const Color(0xFF081F19),
        appBar: AppBar(title: const Text('Nearby Landmarks')),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 750),
                child: const NearbyLandmarksSection(
                  propertyLocation: propertyLocation,
                  landmarks: landmarks,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
