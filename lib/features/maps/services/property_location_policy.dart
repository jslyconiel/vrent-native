import '../config/service_area_config.dart';
import '../data/oroquieta_barangays.dart';
import '../data/oroquieta_city_boundary.dart';
import '../models/geo_point.dart';
import 'city_boundary_validator.dart';
import 'property_address_validator.dart';

class PropertyLocationPolicy {
  const PropertyLocationPolicy();

  static const PropertyAddressValidator _addressValidator =
      PropertyAddressValidator();

  String? validateAddress({
    required String city,
    required String barangay,
    required String street,
  }) {
    return _addressValidator.validateCity(city) ??
        _addressValidator.validateBarangay(barangay) ??
        _addressValidator.validateStreet(street);
  }

  String? validateCoordinates(GeoPoint? point, {bool required = true}) {
    if (point == null || !point.hasLocation) {
      return required ? 'Select a valid property location on the map.' : null;
    }

    return null;
  }

  String? validatePublication({
    required String city,
    required String barangay,
    required String street,
    required GeoPoint? point,
  }) {
    final addressError = validateAddress(
      city: city,
      barangay: barangay,
      street: street,
    );

    if (addressError != null) {
      return addressError;
    }

    final coordinateError = validateCoordinates(point);

    if (coordinateError != null) {
      return coordinateError;
    }

    final status = OroquietaCityBoundary.validate(point!);

    switch (status) {
      case CityBoundaryStatus.inside:
        return null;

      case CityBoundaryStatus.outside:
        return 'The property must be within Oroquieta City.';

      case CityBoundaryStatus.invalidCoordinates:
        return 'Invalid property coordinates.';

      case CityBoundaryStatus.boundaryUnavailable:
        return 'City boundary verification is unavailable. '
            'Save the property as a draft instead.';
    }
  }

  String normalizeCity(String city) {
    return ServiceAreaConfig.normalizeCity(city);
  }

  String normalizeBarangay(String barangay) {
    return OroquietaBarangays.requireValid(barangay);
  }

  String formatAddress({required String street, required String barangay}) {
    return _addressValidator.buildAddress(street: street, barangay: barangay);
  }

  bool get geographicVerificationReady => OroquietaCityBoundary.isReady;
}
