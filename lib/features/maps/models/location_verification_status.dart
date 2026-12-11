enum LocationVerificationStatus {
  notVerified,
  verified,
  outdated,
  unavailable,
  unknown;

  static LocationVerificationStatus fromValue(String value) {
    switch (value) {
      case 'not_verified':
        return LocationVerificationStatus.notVerified;

      case 'verified':
        return LocationVerificationStatus.verified;

      case 'verification_outdated':
        return LocationVerificationStatus.outdated;

      case 'verification_unavailable':
        return LocationVerificationStatus.unavailable;

      default:
        return LocationVerificationStatus.unknown;
    }
  }

  String get label {
    switch (this) {
      case LocationVerificationStatus.notVerified:
        return 'Not verified';

      case LocationVerificationStatus.verified:
        return 'Location verified';

      case LocationVerificationStatus.outdated:
        return 'Verification outdated';

      case LocationVerificationStatus.unavailable:
        return 'Verification unavailable';

      case LocationVerificationStatus.unknown:
        return 'Status unknown';
    }
  }

  String get description {
    switch (this) {
      case LocationVerificationStatus.notVerified:
        return 'Verify your property address and map pin.';

      case LocationVerificationStatus.verified:
        return 'Your saved location matches the verified service area.';

      case LocationVerificationStatus.outdated:
        return 'Your property location or geographic data has changed.';

      case LocationVerificationStatus.unavailable:
        return 'Official geographic verification is not available yet.';

      case LocationVerificationStatus.unknown:
        return 'Refresh to retrieve your property verification status.';
    }
  }
}

class PropertyLocationVerification {
  final String propertyId;

  final LocationVerificationStatus status;

  final bool verificationEnabled;

  final bool published;

  final String boundaryVersion;

  const PropertyLocationVerification({
    required this.propertyId,
    required this.status,
    required this.verificationEnabled,
    required this.published,
    this.boundaryVersion = '',
  });

  bool get isVerified =>
      verificationEnabled && status == LocationVerificationStatus.verified;

  bool get canRequestVerification =>
      verificationEnabled &&
      (status == LocationVerificationStatus.notVerified ||
          status == LocationVerificationStatus.outdated);

  factory PropertyLocationVerification.fromMap(Map<String, dynamic> map) {
    return PropertyLocationVerification(
      propertyId: map['propertyId']?.toString() ?? '',
      status: LocationVerificationStatus.fromValue(
        map['status']?.toString() ?? '',
      ),
      verificationEnabled: map['verificationEnabled'] == true,
      published: map['published'] == true,
      boundaryVersion: map['boundaryVersion']?.toString() ?? '',
    );
  }
}

class LocationVerificationConfig {
  final String city;

  final String province;

  final String country;

  final bool verificationEnabled;

  final bool boundaryReady;

  final bool barangayDirectoryReady;

  final String boundaryVersion;

  const LocationVerificationConfig({
    required this.city,
    required this.province,
    required this.country,
    required this.verificationEnabled,
    required this.boundaryReady,
    required this.barangayDirectoryReady,
    required this.boundaryVersion,
  });

  bool get isReady =>
      verificationEnabled && boundaryReady && barangayDirectoryReady;

  factory LocationVerificationConfig.fromMap(Map<String, dynamic> map) {
    return LocationVerificationConfig(
      city: map['city']?.toString() ?? '',
      province: map['province']?.toString() ?? '',
      country: map['country']?.toString() ?? '',
      verificationEnabled: map['verificationEnabled'] == true,
      boundaryReady: map['boundaryReady'] == true,
      barangayDirectoryReady: map['barangayDirectoryReady'] == true,
      boundaryVersion: map['boundaryVersion']?.toString() ?? '',
    );
  }
}
