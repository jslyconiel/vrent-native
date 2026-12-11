import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/core/config/firebase_safety_guard.dart';

void main() {
  test('valid development Firebase configuration', () {
    expect(
      FirebaseSafetyGuard.validate(
        projectId: 'vrent-bh',
        environment: 'development',
        useEmulators: true,
      ),
      isEmpty,
    );
  });

  test('incorrect Firebase project is rejected', () {
    expect(
      FirebaseSafetyGuard.validate(
        projectId: 'incorrect-project',
        environment: 'development',
        useEmulators: true,
      ),
      contains('Unexpected Firebase project.'),
    );
  });

  test('development requires Firebase emulators', () {
    expect(
      FirebaseSafetyGuard.validate(
        projectId: 'vrent-bh',
        environment: 'development',
        useEmulators: false,
      ),
      isNotEmpty,
    );
  });

  test('production Firebase access remains blocked', () {
    expect(
      FirebaseSafetyGuard.validate(
        projectId: 'vrent-bh',
        environment: 'production',
        useEmulators: false,
      ),
      contains('Production Firebase access is not approved.'),
    );
  });

  test('production cannot use emulators', () {
    expect(
      FirebaseSafetyGuard.validate(
        projectId: 'vrent-bh',
        environment: 'production',
        useEmulators: true,
      ),
      contains('Production cannot use Firebase emulators.'),
    );
  });

  test('unknown environment is rejected', () {
    expect(
      FirebaseSafetyGuard.validate(
        projectId: 'vrent-bh',
        environment: 'unknown',
        useEmulators: false,
      ),
      isNotEmpty,
    );
  });

  test('authentication emulator port is correct', () {
    expect(FirebaseSafetyGuard.authenticationPort, 9095);
  });

  test('Firestore emulator port is correct', () {
    expect(FirebaseSafetyGuard.firestorePort, 8085);
  });

  test('Android emulator host is correct', () {
    expect(FirebaseSafetyGuard.androidEmulatorHost, '10.0.2.2');
  });

  test('web emulator host is correct', () {
    expect(FirebaseSafetyGuard.webEmulatorHost, '127.0.0.1');
  });
}
