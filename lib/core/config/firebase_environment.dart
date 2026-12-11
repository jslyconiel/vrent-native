import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FirebaseEnvironment {
  FirebaseEnvironment._();

  static const bool useEmulators = bool.fromEnvironment(
    'USE_FIREBASE_EMULATORS',
    defaultValue: false,
  );

  static const int authPort = 9095;
  static const int firestorePort = 8085;

  static String get host {
    if (kIsWeb) {
      return '127.0.0.1';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return '10.0.2.2';
    }

    return '127.0.0.1';
  }

  static Future<void> configure() async {
    if (!useEmulators) {
      debugPrint('VRent: Production Firebase mode');
      return;
    }

    if (kReleaseMode) {
      throw StateError('Firebase emulator mode is disabled in release builds.');
    }

    await FirebaseAuth.instance.useAuthEmulator(host, authPort);

    FirebaseFirestore.instance.useFirestoreEmulator(host, firestorePort);

    debugPrint('================================');
    debugPrint('VRent: LOCAL FIREBASE MODE');
    debugPrint('Authentication: $host:$authPort');
    debugPrint('Firestore: $host:$firestorePort');
    debugPrint('================================');
  }
}
