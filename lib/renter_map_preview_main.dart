import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/maps/models/geo_point.dart';
import 'features/maps/models/property_map_item.dart';
import 'features/maps/screens/renter_property_map_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const RenterMapPreviewApp());
}

class RenterMapPreviewApp extends StatelessWidget {
  const RenterMapPreviewApp({super.key});

  static const properties = [
    PropertyMapItem(
      id: 'demo-1',
      title: 'Emerald Residence',
      propertyType: 'Boarding House',
      location: 'Ozamiz City',
      point: GeoPoint(latitude: 8.1456, longitude: 123.8444),
      price: 3800,
      availableSlots: 3,
      ownerVerified: true,
      isPublished: true,
    ),

    PropertyMapItem(
      id: 'demo-2',
      title: 'Golden Haven',
      propertyType: 'Apartment',
      location: 'Ozamiz City',
      point: GeoPoint(latitude: 8.1490, longitude: 123.8420),
      price: 4200,
      availableSlots: 2,
      ownerVerified: true,
      isPublished: true,
    ),

    PropertyMapItem(
      id: 'demo-3',
      title: 'Ivory Student House',
      propertyType: 'Boarding House',
      location: 'Ozamiz City',
      point: GeoPoint(latitude: 8.1420, longitude: 123.8460),
      price: 2500,
      availableSlots: 5,
      isPublished: true,
    ),

    PropertyMapItem(
      id: 'demo-4',
      title: 'Forest Living',
      propertyType: 'Room',
      location: 'Ozamiz City',
      point: GeoPoint(latitude: 8.1470, longitude: 123.8490),
      price: 2800,
      availableSlots: 0,
      ownerVerified: true,
      isPublished: true,
    ),

    PropertyMapItem(
      id: 'demo-5',
      title: 'Champagne Suites',
      propertyType: 'Apartment',
      location: 'Ozamiz City',
      point: GeoPoint(latitude: 8.1400, longitude: 123.8410),
      price: 3500,
      availableSlots: 4,
      ownerVerified: true,
      isPublished: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'VRent Map Preview',
      theme: AppTheme.dark,
      home: Builder(
        builder: (context) {
          return RenterPropertyMapScreen(
            properties: properties,
            onViewProperty: (propertyId) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Selected property: $propertyId')),
              );
            },
          );
        },
      ),
    );
  }
}
