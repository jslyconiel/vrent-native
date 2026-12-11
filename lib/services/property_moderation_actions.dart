import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PropertyModerationActions {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> setRestriction({
    required String roomId,
    required bool restricted,
    required String reason,
  }) async {
    final user = _auth.currentUser;

    if (user == null || !user.emailVerified) {
      throw StateError('Verified authentication is required.');
    }

    final description = reason.trim();

    if (description.length < 5 || description.length > 500) {
      throw ArgumentError('Reason must contain between 5 and 500 characters.');
    }

    final actorRef = _db.collection('users').doc(user.uid);
    final roomRef = _db.collection('rooms').doc(roomId);
    final auditRef = _db.collection('audit_logs').doc();

    await _db.runTransaction<void>((transaction) async {
      final actorSnapshot = await transaction.get(actorRef);
      final roomSnapshot = await transaction.get(roomRef);

      final actor = actorSnapshot.data();
      final room = roomSnapshot.data();

      if (actor == null) {
        throw StateError('Administrator profile not found.');
      }

      final role = actor['role'];

      if ((role != 'admin' && role != 'super_admin') ||
          actor['isSuspended'] != false) {
        throw StateError('Permission denied.');
      }

      if (room == null) {
        throw StateError('Property not found.');
      }

      final previousStatus = room['isRestricted'] == true;

      if (previousStatus == restricted) {
        throw StateError('Property already has this status.');
      }

      transaction.update(roomRef, {
        'isRestricted': restricted,
        'isPublished': false,
        'moderationReason': description,
        'moderatedBy': user.uid,
        'moderatedAt': FieldValue.serverTimestamp(),
        'lastAdminActionId': auditRef.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.set(auditRef, {
        'actorId': user.uid,
        'actorName': actor['fullName'],
        'actorRole': role,
        'action': restricted
            ? 'PROPERTY_RESTRICTED'
            : 'PROPERTY_RESTRICTION_LIFTED',
        'targetId': roomId,
        'targetType': 'property',
        'description': description,
        'previousStatus': previousStatus,
        'newStatus': restricted,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
