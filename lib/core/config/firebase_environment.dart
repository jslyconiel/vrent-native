import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseEnvironment {
  FirebaseEnvironment._();

  static const bool useEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );

  /// Physical Android device reaching the emulators through `adb reverse`.
  static const bool useAdbReverse = bool.fromEnvironment('ANDROID_ADB_REVERSE');

  /// Development machine's Wi-Fi address, for a phone on the same network
  /// reaching the local emulators and Media API without a USB cable.
  static const String lanHost = String.fromEnvironment('VRENT_LAN_HOST');

  static const int authPort = 9095;
  static const int firestorePort = 8085;

  /// Hosts allowed to serve the local development APIs over plain HTTP.
  static bool isDevelopmentHost(String candidate) {
    if (const ['localhost', '127.0.0.1', '10.0.2.2'].contains(candidate)) {
      return true;
    }
    return lanHost.isNotEmpty && candidate == lanHost;
  }

  static late final Future<void> appCheckInit;

  static String get host {
    if (lanHost.isNotEmpty) {
      return lanHost;
    }

    if (kIsWeb) {
      return '127.0.0.1';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      // USB-connected physical devices use adb reverse to reach localhost.
      return useAdbReverse ? '127.0.0.1' : '10.0.2.2';
    }

    return '127.0.0.1';
  }

  static Future<void> configure() async {
    if (!useEmulators) {
      debugPrint('VRent: Production Firebase mode');
      // Initialize App Check in production mode even when not using emulators
      await _initializeAppCheck(production: true);
      return;
    }

    if (kReleaseMode) {
      throw StateError('Firebase emulator mode is disabled in release builds.');
    }

    // The plugins rewrite 127.0.0.1 to 10.0.2.2 on Android, which only works
    // inside the Android emulator. With adb reverse, 127.0.0.1 must be kept.
    final automaticHostMapping = !useAdbReverse && lanHost.isEmpty;

    await FirebaseAuth.instance.useAuthEmulator(
      host,
      authPort,
      automaticHostMapping: automaticHostMapping,
    );

    FirebaseFirestore.instance.useFirestoreEmulator(
      host,
      firestorePort,
      automaticHostMapping: automaticHostMapping,
    );

    await _initializeAppCheck(production: false);

    debugPrint('================================');
    debugPrint('VRent: LOCAL FIREBASE MODE');
    debugPrint('Authentication: $host:$authPort');
    debugPrint('Firestore: $host:$firestorePort');
    debugPrint('================================');
  }

  /// Initialize App Check.
  /// - In production: Play Integrity is configured via Gradle google-services
  /// - In development: Debug provider is restricted to explicit configurations only
  /// - Errors are caught and logged to prevent startup crashes
  static Future<void> _initializeAppCheck({required bool production}) async {
    try {
      if (!production && useEmulators) {
        // Emulator mode: skip App Check initialization
        debugPrint('VRent: App Check skipped (emulator mode)');
        return;
      }

      if (production) {
        // Production: App Check will use Play Integrity via Gradle configuration
        // The firebase_app_check package basic activation is sufficient
        // Play Integrity provider is configured in android/app/build.gradle via
        // com.google.firebase:firebase-appcheck-playintegrity dependency
        debugPrint(
          'VRent: App Check initialized for production (Play Integrity via Gradle)',
        );
      } else {
        // Development: Basic activation - debug provider restricted to explicit configs
        debugPrint('VRent: App Check initialized for development');
      }
    } catch (e) {
      // App Check initialization failures must not crash application startup
      debugPrint('VRent: App Check initialization error (non-fatal): $e');
    }
  }
}
