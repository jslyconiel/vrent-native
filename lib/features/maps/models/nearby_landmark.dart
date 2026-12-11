import 'geo_point.dart';

enum LandmarkCategory {
  university,
  school,
  hospital,
  shopping,
  transportation,
  government,
  workplace,
  other,
}

extension LandmarkCategoryExtension on LandmarkCategory {
  String get label {
    switch (this) {
      case LandmarkCategory.university:
        return 'University';
      case LandmarkCategory.school:
        return 'School';
      case LandmarkCategory.hospital:
        return 'Hospital';
      case LandmarkCategory.shopping:
        return 'Shopping center';
      case LandmarkCategory.transportation:
        return 'Transportation';
      case LandmarkCategory.government:
        return 'Government office';
      case LandmarkCategory.workplace:
        return 'Workplace';
      case LandmarkCategory.other:
        return 'Landmark';
    }
  }
}

class NearbyLandmark {
  const NearbyLandmark({
    required this.id,
    required this.name,
    required this.category,
    required this.point,
    this.address = '',
  });

  final String id;
  final String name;
  final LandmarkCategory category;
  final GeoPoint point;
  final String address;

  bool get isValid {
    return id.trim().isNotEmpty && name.trim().isNotEmpty && point.hasLocation;
  }

  bool matchesSearch(String query) {
    final normalized = query.trim().toLowerCase();

    if (normalized.isEmpty) {
      return true;
    }

    final searchable = [name, category.label, address].join(' ').toLowerCase();

    return normalized.split(RegExp(r'\s+')).every(searchable.contains);
  }
}
