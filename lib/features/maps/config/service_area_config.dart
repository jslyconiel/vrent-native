import '../models/geo_point.dart';

class ServiceAreaConfig {
  const ServiceAreaConfig._();

  static const String city = 'Oroquieta City';

  static const String province = 'Misamis Occidental';

  static const String region = 'Northern Mindanao';

  static const String country = 'Philippines';

  static const String postalCode = '7207';

  static const String countryCode = 'PH';

  static const String currencyCode = 'PHP';

  static const String currencySymbol = '₱';

  static const String timeZone = 'Asia/Manila';

  static const String fullAddress =
      'Oroquieta City, Misamis Occidental, Philippines';

  static const GeoPoint center = GeoPoint(
    latitude: 8.4859,
    longitude: 123.8078,
  );

  static const double defaultSearchRadiusKm = 5;

  static const double maximumSearchRadiusKm = 30;

  static const bool restrictToServiceArea = true;

  static String _normalize(String value) {
    return value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  }

  static bool isSupportedCity(String value) {
    final normalized = _normalize(value);

    return normalized == 'oroquieta' ||
        normalized == 'oroquieta city' ||
        normalized == 'city of oroquieta';
  }

  static String normalizeCity(String value) {
    if (!isSupportedCity(value)) {
      throw const FormatException(
        'VRent only supports properties '
        'within Oroquieta City.',
      );
    }

    return city;
  }

  static String formatAddress({required String barangay, String street = ''}) {
    return [
      street.trim(),
      barangay.trim(),
      city,
      province,
      country,
    ].where((part) => part.isNotEmpty).join(', ');
  }
}
