import 'runtime_environment.dart';

abstract final class FirebaseSafetyGuard {
  static const String expectedProjectId = 'vrent-bh';

  static const int authenticationPort = 9095;

  static const int firestorePort = 8085;

  static const String webEmulatorHost = '127.0.0.1';

  static const String androidEmulatorHost = '10.0.2.2';

  static const bool productionFirebaseApproved = false;

  static List<String> validate({
    required String projectId,
    required String environment,
    required bool useEmulators,
  }) {
    final errors = <String>[];

    if (projectId != expectedProjectId) {
      errors.add('Unexpected Firebase project.');
    }

    if (environment != 'development' && environment != 'production') {
      errors.add('Unknown Firebase environment.');
    }

    if (environment == 'development' && !useEmulators) {
      errors.add('Development must use Firebase emulators.');
    }

    if (environment == 'production') {
      if (!productionFirebaseApproved ||
          !RuntimeEnvironment.productionApproved) {
        errors.add('Production Firebase access is not approved.');
      }

      if (useEmulators) {
        errors.add('Production cannot use Firebase emulators.');
      }
    }

    return errors;
  }

  static void ensureSafe({required String projectId}) {
    RuntimeEnvironment.ensureValid();

    final errors = validate(
      projectId: projectId,
      environment: RuntimeEnvironment.environmentName,
      useEmulators: RuntimeEnvironment.useFirebaseEmulators,
    );

    if (errors.isNotEmpty) {
      throw StateError(errors.join('\n'));
    }
  }
}
