import '../config/service_area_config.dart';
import '../data/oroquieta_barangays.dart';

class PropertyAddressValidator {
  const PropertyAddressValidator();

  String? validateCity(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'City is required.';
    }

    if (!ServiceAreaConfig.isSupportedCity(value)) {
      return 'VRent only supports Oroquieta City.';
    }

    return null;
  }

  String? validateBarangay(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please select a barangay.';
    }

    if (!OroquietaBarangays.isValid(value)) {
      return 'Select a valid Oroquieta City barangay.';
    }

    return null;
  }

  String? validateStreet(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter the property address.';
    }

    if (value.trim().length > 250) {
      return 'Address must not exceed 250 characters.';
    }

    return null;
  }

  bool isSupportedAddress({required String city, required String barangay}) {
    return validateCity(city) == null && validateBarangay(barangay) == null;
  }

  String buildAddress({
    required String street,
    required String barangay,
    String city = ServiceAreaConfig.city,
  }) {
    final cityError = validateCity(city);
    final barangayError = validateBarangay(barangay);
    final streetError = validateStreet(street);

    final error = cityError ?? barangayError ?? streetError;

    if (error != null) {
      throw FormatException(error);
    }

    return [
      street.trim(),
      OroquietaBarangays.requireValid(barangay),
      ServiceAreaConfig.city,
      ServiceAreaConfig.province,
      ServiceAreaConfig.postalCode,
      ServiceAreaConfig.country,
    ].join(', ');
  }
}
