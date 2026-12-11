import 'geo_point.dart';
import 'neighborhood_category.dart';

class NeighborhoodEstablishment {
  final String id;
  final String name;
  final NeighborhoodCategory category;
  final String address;
  final String city;
  final String barangay;
  final GeoPoint? point;
  final String description;
  final String source;
  final bool coordinatesVerified;
  final bool isActive;

  const NeighborhoodEstablishment({
    required this.id,
    required this.name,
    required this.category,
    required this.address,
    this.city = 'Oroquieta City',
    this.barangay = '',
    this.point,
    this.description = '',
    this.source = '',
    this.coordinatesVerified = false,
    this.isActive = true,
  });

  bool get isWithinServiceArea => city.trim() == 'Oroquieta City';

  bool get hasLocation => point != null && point!.hasLocation;

  bool get hasVerifiedLocation =>
      coordinatesVerified && hasLocation && source.trim().isNotEmpty;

  bool get isValid =>
      id.trim().isNotEmpty &&
      name.trim().isNotEmpty &&
      address.trim().isNotEmpty &&
      isWithinServiceArea;

  bool get canDisplay => isActive && isValid && hasVerifiedLocation;

  bool get isEssential => category.isEssential;

  String get categoryLabel => category.label;

  String get fullAddress {
    final parts = [
      address.trim(),
      barangay.trim(),
      city.trim(),
      'Misamis Occidental',
      'Philippines',
    ];

    return parts.where((part) => part.isNotEmpty).toSet().join(', ');
  }

  bool matchesSearch(String query) {
    final keyword = query.trim().toLowerCase();

    if (keyword.isEmpty) return true;

    final searchable = [
      name,
      address,
      city,
      barangay,
      description,
      category.label,
    ].join(' ').toLowerCase();

    return searchable.contains(keyword);
  }
}

class NearbyEstablishment {
  final NeighborhoodEstablishment establishment;
  final double distanceMeters;

  const NearbyEstablishment({
    required this.establishment,
    required this.distanceMeters,
  });

  bool get isValid =>
      establishment.canDisplay &&
      distanceMeters.isFinite &&
      distanceMeters >= 0;

  double get distanceKilometers => distanceMeters / 1000;

  bool get isVeryClose => isValid && distanceMeters <= 500;

  bool get isNearby => isValid && distanceMeters <= 1000;

  String get formattedDistance {
    if (!isValid) return 'Unavailable';

    if (distanceMeters < 1000) {
      return '${distanceMeters.round()} m';
    }

    return '${distanceKilometers.toStringAsFixed(1)} km';
  }

  String get proximityLabel {
    if (!isValid) return 'Unavailable';

    if (distanceMeters <= 500) return 'Very close';
    if (distanceMeters <= 1000) return 'Nearby';
    if (distanceMeters <= 3000) return 'Within 3 km';

    return 'Further away';
  }
}
