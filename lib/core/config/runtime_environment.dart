enum VRentEnvironment { development, production }

abstract final class RuntimeEnvironment {
  static const String environmentName = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'unconfigured',
  );

  static const bool useFirebaseEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );

  static const String mediaApiUrl = String.fromEnvironment(
    'MEDIA_API_URL',
    defaultValue: '',
  );

  static const bool messagingEnabled = bool.fromEnvironment(
    'ENABLE_VRENT_MESSAGING',
    defaultValue: false,
  );

  static const bool paymentsEnabled = bool.fromEnvironment(
    'ENABLE_VRENT_PAYMENTS',
    defaultValue: false,
  );

  static const bool productionApproved = false;

  static const String applicationName = 'VRent';

  static const String supportedCity = 'Oroquieta City';

  static const String province = 'Misamis Occidental';

  static const String country = 'Philippines';

  static const String currency = 'PHP';

  static const String timezone = 'Asia/Manila';

  static bool get isDevelopment => environmentName == 'development';

  static bool get isProduction => environmentName == 'production';

  static List<String> validate({
    required String environment,
    required bool emulators,
    required String apiUrl,
    required bool messaging,
    required bool payments,
  }) {
    final errors = <String>[];

    if (environment != 'development' && environment != 'production') {
      errors.add('Application environment is not configured.');
      return errors;
    }

    final uri = Uri.tryParse(apiUrl);

    if (uri == null ||
        !uri.hasAuthority ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      errors.add('Invalid API endpoint.');
      return errors;
    }

    const developmentHosts = {'localhost', '127.0.0.1', '10.0.2.2'};

    if (environment == 'development') {
      if (!emulators) {
        errors.add('Development requires Firebase emulators.');
      }

      if (!developmentHosts.contains(uri.host)) {
        errors.add('Development API must use a local emulator host.');
      }

      if (uri.scheme != 'http' || uri.port != 8787) {
        errors.add('Development API must use HTTP port 8787.');
      }
    }

    if (environment == 'production') {
      if (!productionApproved) {
        errors.add('Production deployment is not approved.');
      }

      if (emulators) {
        errors.add('Production cannot use Firebase emulators.');
      }

      if (uri.scheme != 'https') {
        errors.add('Production API must use HTTPS.');
      }

      if (developmentHosts.contains(uri.host) ||
          uri.host.endsWith('.example')) {
        errors.add('Production API endpoint is not configured.');
      }
    }

    if (messaging) {
      errors.add('Messaging activation is not approved.');
    }

    if (payments) {
      errors.add('Payment activation is not approved.');
    }

    return errors;
  }

  static List<String> validateCurrent() {
    return validate(
      environment: environmentName,
      emulators: useFirebaseEmulators,
      apiUrl: mediaApiUrl,
      messaging: messagingEnabled,
      payments: paymentsEnabled,
    );
  }

  static void ensureValid() {
    final errors = validateCurrent();

    if (errors.isNotEmpty) {
      throw StateError(errors.join('\n'));
    }
  }
}
