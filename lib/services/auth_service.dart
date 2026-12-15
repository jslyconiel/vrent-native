import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db = FirebaseFirestore.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.userChanges();

  // Register a renter or owner.
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    if (role != UserRole.renter && role != UserRole.owner) {
      throw StateError('Invalid registration role.');
    }

    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = credential.user;

    if (user == null) {
      throw StateError('Registration failed.');
    }

    final appUser = AppUser(
      uid: user.uid,
      fullName: fullName.trim(),
      email: user.email!,
      role: role,
      isVerified: false,
      isSuspended: false,
    );

    try {
      await _db.collection('users').doc(user.uid).set({
        ...appUser.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      try {
        await user.delete();
      } finally {
        await _auth.signOut();
      }

      rethrow;
    }

    await user.sendEmailVerification();
  }

  // Login.
  Future<void> login({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  // Retrieve user profile in real time.
  Stream<AppUser?> watchProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();

      if (data == null) {
        return null;
      }

      return AppUser.fromMap(snapshot.id, data);
    });
  }

  // Send email verification.
  Future<void> sendVerificationEmail() async {
    await _auth.currentUser?.sendEmailVerification();
  }

  // Refresh verification status.
  /// Reloads the authenticated user and refreshes the authentication token
  /// without modifying protected verification fields.
  /// - Firebase Auth emailVerified is the source for email verification state.
  /// - Firestore isVerified is the administrator-controlled owner verification field.
  /// - Only authorized administrators may change Firestore isVerified.
  /// - Account suspension and RBAC remain enforced.
  Future<void> refreshUser() async {
    await _auth.currentUser?.reload();
    await _auth.currentUser?.getIdToken(true);
  }

  Future<void> updateProfile({
    required String uid,
    required String fullName,
    required String phoneNumber,
    required String location,
    required String barangay,
  }) async {
    final user = _auth.currentUser;

    if (user == null || user.uid != uid) {
      throw StateError('Your session has changed.');
    }

    final cleanName = fullName.trim();
    final cleanPhone = phoneNumber.trim();
    final cleanLocation = location.trim();
    final cleanBarangay = barangay.trim();

    if (cleanName.length < 2 || cleanName.length > 100) {
      throw ArgumentError('Enter a valid full name.');
    }

    if (cleanPhone.isNotEmpty &&
        !RegExp(r'^[0-9+()\- ]{7,20}$').hasMatch(cleanPhone)) {
      throw ArgumentError('Enter a valid phone number.');
    }

    if (cleanLocation.length > 250 || cleanBarangay.length > 100) {
      throw ArgumentError('Location details are too long.');
    }

    await _db.collection('users').doc(uid).update({
      'fullName': cleanName,
      'phoneNumber': cleanPhone,
      'location': cleanLocation,
      'barangay': cleanBarangay,
    });
  }

  // Reset password.
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }

  // Logout.
  Future<void> logout() async {
    await _auth.signOut();
  }
}
