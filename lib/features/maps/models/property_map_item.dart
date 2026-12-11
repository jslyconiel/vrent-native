import 'geo_point.dart';

class PropertyMapItem {
  const PropertyMapItem({
    required this.id,
    required this.title,
    required this.propertyType,
    required this.location,
    required this.point,
    required this.price,
    required this.availableSlots,
    this.ownerVerified = false,
    this.imageUrl = '',
    this.isPublished = false,
    this.isRestricted = false,
  });

  final String id;
  final String title;
  final String propertyType;
  final String location;
  final GeoPoint point;
  final double price;
  final int availableSlots;
  final bool ownerVerified;
  final String imageUrl;
  final bool isPublished;
  final bool isRestricted;

  bool get hasLocation => point.hasLocation;

  bool get isAvailable => availableSlots > 0;

  bool get hasValidPrice => price.isFinite && price > 0;

  bool get canDisplay {
    return id.trim().isNotEmpty &&
        isPublished &&
        !isRestricted &&
        hasLocation &&
        hasValidPrice;
  }

  bool matchesSearch(String query) {
    final normalized = query.trim().toLowerCase();

    if (normalized.isEmpty) {
      return true;
    }

    final searchable = [title, propertyType, location].join(' ').toLowerCase();

    return normalized.split(RegExp(r'\s+')).every(searchable.contains);
  }
}
