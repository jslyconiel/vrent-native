import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RoleManagementActions {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<void> changeRole({
    required String targetUid,
    required String newRole,
    required String reason,
  }) async {
    final user = _auth.currentUser;

    if (user == null || !user.emailVerified) {
      throw StateError('Verified authentication required.');
    }

    if (targetUid == user.uid) {
      throw StateError('You cannot modify your own role.');
    }

    if (!['admin', 'renter'].contains(newRole)) {
      throw ArgumentError('Unsupported role.');
    }

    final description = reason.trim();

    if (description.length < 5 || description.length > 500) {
      throw ArgumentError('Reason must contain 5 to 500 characters.');
    }

    final actorRef = _db.collection('users').doc(user.uid);
    final targetRef = _db.collection('users').doc(targetUid);
    final auditRef = _db.collection('audit_logs').doc();

    await _db.runTransaction<void>((transaction) async {
      final actorSnapshot = await transaction.get(actorRef);
      final targetSnapshot = await transaction.get(targetRef);

      final actor = actorSnapshot.data();
      final target = targetSnapshot.data();

      if (actor == null ||
          actor['role'] != 'super_admin' ||
          actor['isSuspended'] != false) {
        throw StateError('Super Administrator access required.');
      }

      if (target == null) {
        throw StateError('Target account not found.');
      }

      final previousRole = target['role'];

      final promotion = previousRole == 'renter' && newRole == 'admin';

      final revocation = previousRole == 'admin' && newRole == 'renter';

      if (!promotion && !revocation) {
        throw StateError('This role transition is prohibited.');
      }

      if (promotion && target['isSuspended'] != false) {
        throw StateError('Suspended accounts cannot become administrators.');
      }

      transaction.update(targetRef, {
        'role': newRole,
        'lastAdminActionId': auditRef.id,
      });

      transaction.set(auditRef, {
        'actorId': user.uid,
        'actorName': actor['fullName'],
        'actorRole': 'super_admin',
        'action': promotion ? 'ROLE_ASSIGNED' : 'ROLE_CHANGED',
        'targetId': targetUid,
        'targetType': 'user',
        'description': description,
        'previousStatus': previousRole,
        'newStatus': newRole,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
