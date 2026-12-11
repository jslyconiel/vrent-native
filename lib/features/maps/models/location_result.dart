import 'device_location.dart';
import 'location_status.dart';

class LocationResult {
  const LocationResult({
    required this.status,
    this.location,
    this.errorMessage,
  });

  final LocationStatus status;

  final DeviceLocation? location;

  final String? errorMessage;

  bool get isSuccess {
    return status == LocationStatus.available &&
        location != null &&
        location!.isValid;
  }

  bool get isLoading => status.isLoading;

  String get title => status.title;

  String get message => errorMessage ?? status.message;

  factory LocationResult.success(DeviceLocation location) {
    if (!location.isValid) {
      return const LocationResult(
        status: LocationStatus.failed,
        errorMessage: 'Invalid location received.',
      );
    }

    return LocationResult(status: LocationStatus.available, location: location);
  }

  factory LocationResult.failure(LocationStatus status, {String? message}) {
    return LocationResult(status: status, errorMessage: message);
  }
}
