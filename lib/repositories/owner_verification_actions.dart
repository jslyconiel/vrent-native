import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class OwnerVerificationActions {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> setVerification({
    required String ownerUid,
    required bool verified,
    required String reason,
  }) async {
    final actor = _auth.currentUser;

    if (actor == null || !actor.emailVerified) {
      throw StateError('Verified authentication required.');
    }

    if (actor.uid == ownerUid) {
      throw StateError('Self-verification is not allowed.');
    }

    final cleanReason = reason.trim();

    if (cleanReason.length < 5 || cleanReason.length > 500) {
      throw ArgumentError('Reason must contain 5 to 500 characters.');
    }

    final actorRef = _db.collection('users').doc(actor.uid);

    final ownerRef = _db.collection('users').doc(ownerUid);

    final logRef = _db.collection('audit_logs').doc();

    await _db.runTransaction<void>((transaction) async {
      final actorSnapshot = await transaction.get(actorRef);

      final ownerSnapshot = await transaction.get(ownerRef);

      final actorData = actorSnapshot.data();
      final ownerData = ownerSnapshot.data();

      if (actorData == null || ownerData == null) {
        throw StateError('Account not found.');
      }

      final actorRole = actorData['role'];

      if ((actorRole != 'admin' && actorRole != 'super_admin') ||
          actorData['isSuspended'] != false) {
        throw StateError('Administrative access denied.');
      }

      if (ownerData['role'] != 'owner') {
        throw StateError('Only property owners can be verified.');
      }

      if (verified && ownerData['isSuspended'] == true) {
        throw StateError('Suspended owners cannot be approved.');
      }

      final previousStatus = ownerData['isVerified'] == true;

      if (previousStatus == verified) {
        throw StateError('Verification status is unchanged.');
      }

      transaction.update(ownerRef, {
        'isVerified': verified,
        'lastAdminActionId': logRef.id,
      });

      transaction.set(logRef, {
        'actorId': actor.uid,
        'actorName': actorData['fullName'],
        'actorRole': actorRole,
        'action': verified ? 'OWNER_VERIFIED' : 'OWNER_VERIFICATION_REVOKED',
        'targetId': ownerUid,
        'targetType': 'user',
        'description': cleanReason,
        'previousStatus': previousStatus,
        'newStatus': verified,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
