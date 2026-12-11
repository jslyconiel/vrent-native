import '../models/neighborhood_category.dart';
import '../models/neighborhood_establishment.dart';

class OroquietaNeighborhoodDirectory {
  const OroquietaNeighborhoodDirectory._();

  static const String city = 'Oroquieta City';
  static const String province = 'Misamis Occidental';
  static const String country = 'Philippines';

  static const List<NeighborhoodEstablishment> entries = [];

  static List<NeighborhoodEstablishment> get activeEntries => List.unmodifiable(
    entries.where((entry) => entry.isActive && entry.isValid),
  );

  static List<NeighborhoodEstablishment> get verifiedEntries =>
      List.unmodifiable(entries.where((entry) => entry.canDisplay));

  static int get totalCount => entries.length;

  static int get verifiedCount => verifiedEntries.length;

  static bool get isReady => verifiedEntries.isNotEmpty;

  static List<NeighborhoodEstablishment> byCategory(
    NeighborhoodCategory category, {
    bool verifiedOnly = true,
  }) {
    final source = verifiedOnly ? verifiedEntries : activeEntries;

    return List.unmodifiable(
      source.where((entry) => entry.category == category),
    );
  }

  static List<NeighborhoodEstablishment> search(
    String query, {
    NeighborhoodCategory? category,
    bool verifiedOnly = true,
    bool essentialOnly = false,
  }) {
    final source = verifiedOnly ? verifiedEntries : activeEntries;

    final results = source.where((entry) {
      if (category != null && entry.category != category) {
        return false;
      }

      if (essentialOnly && !entry.isEssential) {
        return false;
      }

      return entry.matchesSearch(query);
    }).toList();

    results.sort((a, b) {
      final comparison = a.name.toLowerCase().compareTo(b.name.toLowerCase());

      if (comparison != 0) return comparison;

      return a.id.compareTo(b.id);
    });

    return List.unmodifiable(results);
  }

  static NeighborhoodEstablishment? findById(
    String id, {
    bool verifiedOnly = true,
  }) {
    final source = verifiedOnly ? verifiedEntries : activeEntries;

    for (final entry in source) {
      if (entry.id == id.trim()) {
        return entry;
      }
    }

    return null;
  }

  static Map<NeighborhoodCategory, int> categoryCounts({
    bool verifiedOnly = true,
  }) {
    return Map.unmodifiable({
      for (final category in NeighborhoodCategory.values)
        category: byCategory(category, verifiedOnly: verifiedOnly).length,
    });
  }

  static List<NeighborhoodEstablishment> get essentialEntries =>
      List.unmodifiable(verifiedEntries.where((entry) => entry.isEssential));
}
