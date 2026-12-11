import '../models/property_map_item.dart';

class PropertyMapFilter {
  const PropertyMapFilter({
    this.query = '',
    this.availableOnly = false,
    this.verifiedOnly = false,
    this.maximumPrice,
    this.propertyType,
  });

  final String query;
  final bool availableOnly;
  final bool verifiedOnly;
  final double? maximumPrice;
  final String? propertyType;

  List<PropertyMapItem> apply(Iterable<PropertyMapItem> properties) {
    final result = <PropertyMapItem>[];
    final seenIds = <String>{};

    for (final property in properties) {
      if (!property.canDisplay) continue;

      if (availableOnly && !property.isAvailable) {
        continue;
      }

      if (verifiedOnly && !property.ownerVerified) {
        continue;
      }

      if (maximumPrice != null && property.price > maximumPrice!) {
        continue;
      }

      final type = propertyType?.trim().toLowerCase();

      if (type != null &&
          type.isNotEmpty &&
          type != 'all' &&
          property.propertyType.toLowerCase() != type) {
        continue;
      }

      if (!property.matchesSearch(query)) {
        continue;
      }

      if (!seenIds.add(property.id)) {
        continue;
      }

      result.add(property);
    }

    return List.unmodifiable(result);
  }
}
