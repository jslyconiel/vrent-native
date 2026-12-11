import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';

class AdminUserActions {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> setSuspended({
    required String targetUid,
    required bool suspended,
    required String reason,
  }) async {
    final firebaseUser = _auth.currentUser;

    if (firebaseUser == null) {
      throw StateError('Authentication required.');
    }

    final actorUid = firebaseUser.uid;
    final cleanReason = reason.trim();

    if (actorUid == targetUid) {
      throw StateError('You cannot restrict your own account.');
    }

    if (cleanReason.length < 5 || cleanReason.length > 500) {
      throw ArgumentError('Provide a reason between 5 and 500 characters.');
    }

    final actorRef = _db.collection('users').doc(actorUid);

    final targetRef = _db.collection('users').doc(targetUid);

    final logRef = _db.collection('audit_logs').doc();

    await _db.runTransaction<void>((transaction) async {
      final actorSnapshot = await transaction.get(actorRef);

      final targetSnapshot = await transaction.get(targetRef);

      final actorData = actorSnapshot.data();
      final targetData = targetSnapshot.data();

      if (actorData == null || targetData == null) {
        throw StateError('Required account was not found.');
      }

      final actor = AppUser.fromMap(actorUid, actorData);

      final target = AppUser.fromMap(targetUid, targetData);

      final authorized =
          actor.role == UserRole.admin || actor.role == UserRole.superAdmin;

      if (!authorized || actor.isSuspended) {
        throw StateError('Administrative access denied.');
      }

      if (target.role != UserRole.renter && target.role != UserRole.owner) {
        throw StateError('Administrative accounts are protected.');
      }

      if (target.isSuspended == suspended) {
        throw StateError('The account already has this status.');
      }

      transaction.update(targetRef, {
        'isSuspended': suspended,
        'lastAdminActionId': logRef.id,
      });

      transaction.set(logRef, {
        'actorId': actorUid,
        'actorName': actor.fullName,
        'actorRole': actorData['role'],
        'action': suspended ? 'USER_SUSPENDED' : 'USER_REACTIVATED',
        'targetId': targetUid,
        'targetType': 'user',
        'description': cleanReason,
        'previousStatus': target.isSuspended,
        'newStatus': suspended,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
