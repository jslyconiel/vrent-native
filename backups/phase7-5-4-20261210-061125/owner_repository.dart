import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/room.dart';

class OwnerRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('rooms');

  String get _uid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Authentication is required.');
    }

    return user.uid;
  }

  // ==========================================
  // WATCH OWNER PROPERTIES
  // ==========================================

  Stream<List<Room>> watchProperties() {
    return _rooms.where('ownerId', isEqualTo: _uid).snapshots().map((snapshot) {
      final properties = snapshot.docs.map((document) {
        return Room.fromMap(document.id, document.data());
      }).toList();

      properties.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );

      return properties;
    });
  }

  // ==========================================
  // CREATE OR UPDATE PROPERTY
  // ==========================================

  Future<void> saveProperty({required Room room, required bool editing}) async {
    final uid = _uid;

    if (room.ownerId != uid) {
      throw StateError('You cannot manage another owner’s property.');
    }

    if (editing) {
      final reference = _rooms.doc(room.id);

      await _db.runTransaction<void>((transaction) async {
        final snapshot = await transaction.get(reference);

        if (!snapshot.exists) {
          throw StateError('Property not found.');
        }

        final data = snapshot.data()!;

        if (data['ownerId'] != uid) {
          throw StateError('Permission denied.');
        }

        final updates = room.toMap();

        // Preserve the current publication status.
        updates.remove('isPublished');

        // Administrative fields must never be
        // overwritten by ordinary owner edits.
        updates.remove('isRestricted');
        updates.remove('moderationReason');
        updates.remove('moderatedBy');
        updates.remove('moderatedAt');
        updates.remove('lastAdminActionId');

        transaction.update(reference, {
          ...updates,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });

      return;
    }

    final data = room.toMap();

    data.remove('isRestricted');
    data.remove('moderationReason');
    data.remove('moderatedBy');
    data.remove('moderatedAt');
    data.remove('lastAdminActionId');

    await _rooms.add({
      ...data,

      // All newly created properties start as drafts.
      'isPublished': false,

      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ==========================================
  // PUBLISH OR UNPUBLISH PROPERTY
  // ==========================================

  Future<void> setPublished(String roomId, bool published) async {
    final uid = _uid;
    final reference = _rooms.doc(roomId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      if (!snapshot.exists) {
        throw StateError('Property not found.');
      }

      final data = snapshot.data()!;

      if (data['ownerId'] != uid) {
        throw StateError('You cannot manage another owner’s property.');
      }

      final isRestricted = data['isRestricted'] == true;

      if (published && isRestricted) {
        throw StateError(
          'This property has been restricted by an '
          'administrator and cannot be published.',
        );
      }

      transaction.update(reference, {
        'isPublished': published,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // DELETE PROPERTY
  // ==========================================

  Future<void> deleteProperty(String roomId) async {
    final uid = _uid;
    final reference = _rooms.doc(roomId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      if (!snapshot.exists) {
        throw StateError('Property not found.');
      }

      final data = snapshot.data()!;

      if (data['ownerId'] != uid) {
        throw StateError('Permission denied.');
      }

      if (data['isRestricted'] == true) {
        throw StateError(
          'Restricted properties cannot be deleted. '
          'Please contact an administrator.',
        );
      }

      if (data['isPublished'] == true) {
        throw StateError('Unpublish the property before deleting it.');
      }

      final totalSlots = (data['totalSlots'] as num?)?.toInt() ?? 0;

      final availableSlots = (data['slotsAvailable'] as num?)?.toInt() ?? 0;

      if (availableSlots != totalSlots) {
        throw StateError('Properties with occupied slots cannot be deleted.');
      }

      transaction.delete(reference);
    });
  }
}
