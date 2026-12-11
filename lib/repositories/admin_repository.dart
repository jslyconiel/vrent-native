import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/admin_statistics.dart';
import '../models/app_user.dart';
import '../models/audit_log.dart';
import '../models/room.dart';

class AdminRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('rooms');

  CollectionReference<Map<String, dynamic>> get _auditLogs =>
      _db.collection('audit_logs');

  // Check the currently authenticated account.
  //
  // Firestore security rules remain the actual
  // authorization boundary.

  Future<AppUser> _requireAdmin() async {
    final firebaseUser = _auth.currentUser;

    if (firebaseUser == null) {
      throw StateError('Authentication required.');
    }

    final snapshot = await _users
        .doc(firebaseUser.uid)
        .get(const GetOptions(source: Source.server));

    final data = snapshot.data();

    if (data == null) {
      throw StateError('Administrative profile not found.');
    }

    final user = AppUser.fromMap(snapshot.id, data);

    final authorized =
        user.role == UserRole.admin || user.role == UserRole.superAdmin;

    if (!authorized || user.isSuspended) {
      throw StateError('Administrative access denied.');
    }

    return user;
  }

  // Retrieve registered users.

  Stream<List<AppUser>> watchUsers() async* {
    await _requireAdmin();

    yield* _users.snapshots().map((snapshot) {
      final users = snapshot.docs
          .map((doc) => AppUser.fromMap(doc.id, doc.data()))
          .toList();

      users.sort(
        (a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()),
      );

      return users;
    });
  }

  // Retrieve renter accounts.

  Stream<List<AppUser>> watchRenters() async* {
    await _requireAdmin();

    yield* _users
        .where('role', isEqualTo: 'renter')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AppUser.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  // Retrieve property owner accounts.

  Stream<List<AppUser>> watchOwners() async* {
    await _requireAdmin();

    yield* _users
        .where('role', isEqualTo: 'owner')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AppUser.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  // Retrieve owners awaiting verification.

  Stream<List<AppUser>> watchPendingOwners() {
    return watchOwners().map(
      (owners) => owners
          .where((owner) => !owner.isVerified && !owner.isSuspended)
          .toList(),
    );
  }

  // Retrieve verified and active owners.

  Stream<List<AppUser>> watchVerifiedOwners() {
    return watchOwners().map(
      (owners) => owners
          .where((owner) => owner.isVerified && !owner.isSuspended)
          .toList(),
    );
  }

  // Retrieve all published and unpublished
  // property listings.

  Stream<List<Room>> watchProperties() async* {
    await _requireAdmin();

    yield* _rooms.snapshots().map((snapshot) {
      final rooms = snapshot.docs
          .map((doc) => Room.fromMap(doc.id, doc.data()))
          .toList();

      rooms.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );

      return rooms;
    });
  }

  Stream<List<Room>> watchPublishedProperties() {
    return watchProperties().map(
      (rooms) => rooms.where((room) => room.isPublished).toList(),
    );
  }

  Stream<List<Room>> watchDraftProperties() {
    return watchProperties().map(
      (rooms) => rooms.where((room) => !room.isPublished).toList(),
    );
  }

  // Retrieve an individual user.

  Future<AppUser?> getUser(String uid) async {
    await _requireAdmin();

    final snapshot = await _users.doc(uid).get();

    final data = snapshot.data();

    if (data == null) return null;

    return AppUser.fromMap(snapshot.id, data);
  }

  // Retrieve recent administrative audit logs.

  Stream<List<AuditLog>> watchAuditLogs() async* {
    await _requireAdmin();

    yield* _auditLogs
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => AuditLog.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  // Calculate actual platform statistics.

  Future<AdminStatistics> getStatistics() async {
    await _requireAdmin();

    final results = await Future.wait([
      _users.get(const GetOptions(source: Source.server)),
      _rooms.get(const GetOptions(source: Source.server)),
    ]);

    final users = results[0].docs
        .map((doc) => AppUser.fromMap(doc.id, doc.data()))
        .toList();

    final rooms = results[1].docs
        .map((doc) => Room.fromMap(doc.id, doc.data()))
        .toList();

    final renters = users.where((user) => user.role == UserRole.renter).length;

    final owners = users.where((user) => user.role == UserRole.owner).toList();

    final admins = users
        .where(
          (user) =>
              user.role == UserRole.admin || user.role == UserRole.superAdmin,
        )
        .length;

    final verifiedOwners = owners
        .where((owner) => owner.isVerified && !owner.isSuspended)
        .length;

    final pendingOwners = owners
        .where((owner) => !owner.isVerified && !owner.isSuspended)
        .length;

    final suspendedUsers = users.where((user) => user.isSuspended).length;

    final publishedRooms = rooms.where((room) => room.isPublished).toList();

    final totalSlots = publishedRooms.fold<int>(
      0,
      (total, room) => total + room.totalSlots,
    );

    final availableSlots = publishedRooms.fold<int>(
      0,
      (total, room) => total + room.slotsAvailable,
    );

    return AdminStatistics(
      totalUsers: users.length,
      totalRenters: renters,
      totalOwners: owners.length,
      totalAdmins: admins,
      verifiedOwners: verifiedOwners,
      pendingOwners: pendingOwners,
      suspendedUsers: suspendedUsers,
      totalProperties: rooms.length,
      publishedProperties: publishedRooms.length,
      draftProperties: rooms.length - publishedRooms.length,
      totalSlots: totalSlots,
      availableSlots: availableSlots,
    );
  }
}
