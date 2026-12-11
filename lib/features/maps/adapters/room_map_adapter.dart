import '../models/geo_point.dart';
import '../models/property_map_item.dart';

class RoomMapAdapter {
  const RoomMapAdapter._();

  static PropertyMapItem convert({
    required String id,
    required String title,
    required String propertyType,
    required String location,
    required double latitude,
    required double longitude,
    required double price,
    required int availableSlots,
    required bool ownerVerified,
    required bool isPublished,
    required bool isRestricted,
    String imageUrl = '',
  }) {
    return PropertyMapItem(
      id: id,
      title: title,
      propertyType: propertyType,
      location: location,
      point: GeoPoint(latitude: latitude, longitude: longitude),
      price: price,
      availableSlots: availableSlots,
      ownerVerified: ownerVerified,
      imageUrl: imageUrl,
      isPublished: isPublished,
      isRestricted: isRestricted,
    );
  }
}
