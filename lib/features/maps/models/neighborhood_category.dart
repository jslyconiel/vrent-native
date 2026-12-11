import 'package:material_ui/material_ui.dart';

enum NeighborhoodCategory {
  education,
  healthcare,
  pharmacy,
  shopping,
  food,
  transportation,
  banking,
  government,
  recreation,
  convenience,
  laundry,
  other,
}

extension NeighborhoodCategoryDetails on NeighborhoodCategory {
  String get label => switch (this) {
    NeighborhoodCategory.education => 'Schools & Universities',
    NeighborhoodCategory.healthcare => 'Hospitals & Clinics',
    NeighborhoodCategory.pharmacy => 'Pharmacies',
    NeighborhoodCategory.shopping => 'Markets & Shopping',
    NeighborhoodCategory.food => 'Restaurants & Cafes',
    NeighborhoodCategory.transportation => 'Transportation',
    NeighborhoodCategory.banking => 'Banks & ATMs',
    NeighborhoodCategory.government => 'Government Offices',
    NeighborhoodCategory.recreation => 'Parks & Recreation',
    NeighborhoodCategory.convenience => 'Convenience Stores',
    NeighborhoodCategory.laundry => 'Laundry Services',
    NeighborhoodCategory.other => 'Other Establishments',
  };

  IconData get icon => switch (this) {
    NeighborhoodCategory.education => Icons.school_outlined,
    NeighborhoodCategory.healthcare => Icons.local_hospital_outlined,
    NeighborhoodCategory.pharmacy => Icons.local_pharmacy_outlined,
    NeighborhoodCategory.shopping => Icons.shopping_bag_outlined,
    NeighborhoodCategory.food => Icons.restaurant_outlined,
    NeighborhoodCategory.transportation => Icons.directions_bus_outlined,
    NeighborhoodCategory.banking => Icons.account_balance_outlined,
    NeighborhoodCategory.government => Icons.apartment_outlined,
    NeighborhoodCategory.recreation => Icons.park_outlined,
    NeighborhoodCategory.convenience => Icons.storefront_outlined,
    NeighborhoodCategory.laundry => Icons.local_laundry_service_outlined,
    NeighborhoodCategory.other => Icons.place_outlined,
  };

  bool get isEssential => switch (this) {
    NeighborhoodCategory.education ||
    NeighborhoodCategory.healthcare ||
    NeighborhoodCategory.pharmacy ||
    NeighborhoodCategory.shopping ||
    NeighborhoodCategory.transportation ||
    NeighborhoodCategory.convenience => true,
    _ => false,
  };
}
