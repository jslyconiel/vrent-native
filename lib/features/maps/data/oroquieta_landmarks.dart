import '../models/nearby_landmark.dart';
import '../models/landmark_directory_entry.dart';

class OroquietaLandmarks {
  const OroquietaLandmarks._();

  static const String _city = 'Oroquieta City, Misamis Occidental';

  static const List<LandmarkDirectoryEntry> entries = [
    LandmarkDirectoryEntry(
      id: 'stella-maris-college',
      name: 'Stella Maris College',
      category: LandmarkCategory.school,
      address: _city,
    ),

    LandmarkDirectoryEntry(
      id: 'southern-capital-college',
      name: 'Southern Capital College',
      category: LandmarkCategory.school,
      address: _city,
    ),

    LandmarkDirectoryEntry(
      id: 'misamis-university-oroquieta',
      name: 'Misamis University - Oroquieta',
      category: LandmarkCategory.university,
      address: _city,
    ),

    LandmarkDirectoryEntry(
      id: 'misamis-occidental-national-high-school',
      name: 'Misamis Occidental National High School',
      category: LandmarkCategory.school,
      address: _city,
    ),

    LandmarkDirectoryEntry(
      id: 'oroquieta-central-elementary-school',
      name: 'Oroquieta City Central Elementary School',
      category: LandmarkCategory.school,
      address: _city,
    ),

    LandmarkDirectoryEntry(
      id: 'oroquieta-city-plaza',
      name: 'Oroquieta City Plaza',
      category: LandmarkCategory.other,
      address: _city,
    ),

    LandmarkDirectoryEntry(
      id: 'misamis-occidental-provincial-capitol',
      name: 'Misamis Occidental Provincial Capitol',
      category: LandmarkCategory.government,
      address: _city,
    ),

    LandmarkDirectoryEntry(
      id: 'paseo-de-oroquieta',
      name: 'Paseo de Oroquieta',
      category: LandmarkCategory.other,
      address: _city,
    ),
  ];

  static List<NearbyLandmark> get verifiedLandmarks {
    return List.unmodifiable(
      entries
          .map((entry) => entry.toNearbyLandmark())
          .whereType<NearbyLandmark>(),
    );
  }

  static List<LandmarkDirectoryEntry> get schools {
    return List.unmodifiable(
      entries.where(
        (entry) =>
            entry.category == LandmarkCategory.school ||
            entry.category == LandmarkCategory.university,
      ),
    );
  }

  static List<LandmarkDirectoryEntry> search(
    String query, {
    LandmarkCategory? category,
    bool verifiedOnly = false,
  }) {
    return List.unmodifiable(
      entries.where((entry) {
        if (verifiedOnly && !entry.hasVerifiedLocation) {
          return false;
        }

        if (category != null && entry.category != category) {
          return false;
        }

        return entry.matchesSearch(query);
      }),
    );
  }

  static LandmarkDirectoryEntry? findById(String id) {
    for (final entry in entries) {
      if (entry.id == id) {
        return entry;
      }
    }

    return null;
  }

  static int get totalCount => entries.length;

  static int get verifiedCount => verifiedLandmarks.length;
}
