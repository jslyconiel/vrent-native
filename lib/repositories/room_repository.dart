import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/room.dart';

class RoomRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const String supportedCity = 'Oroquieta City';

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('rooms');

  // ==========================================
  // PUBLISHED MARKETPLACE PROPERTIES
  // ==========================================

  Stream<List<Room>> watchPublishedRooms() {
    return _rooms
        .where('isPublished', isEqualTo: true)
        .where('isRestricted', isEqualTo: false)
        .where('city', isEqualTo: supportedCity)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Room.fromMap(doc.id, doc.data()))
              .where(
                (room) =>
                    room.isPublished &&
                    !room.isRestricted &&
                    room.city == supportedCity,
              )
              .toList(),
        );
  }

  // ==========================================
  // OWNER PROPERTIES
  // ==========================================

  Stream<List<Room>> watchOwnerRooms(String ownerId) {
    return _rooms
        .where('ownerId', isEqualTo: ownerId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => Room.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  // ==========================================
  // PROPERTY DETAILS
  // ==========================================

  Future<Room?> getRoom(String roomId) async {
    final doc = await _rooms.doc(roomId).get();

    final data = doc.data();

    if (data == null) {
      return null;
    }

    return Room.fromMap(doc.id, data);
  }

  // ==========================================
  // FAVORITES COLLECTION
  // ==========================================

  CollectionReference<Map<String, dynamic>> _favorites(String uid) {
    return _db.collection('users').doc(uid).collection('favorites');
  }

  // ==========================================
  // WATCH SAVED PROPERTIES
  // ==========================================

  Stream<Set<String>> watchFavorites(String uid) {
    return _favorites(uid)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.id).toSet());
  }

  // ==========================================
  // SAVE OR REMOVE PROPERTY
  // ==========================================

  Future<void> toggleFavorite({
    required String uid,
    required String roomId,
    required bool isSaved,
  }) async {
    final reference = _favorites(uid).doc(roomId);

    if (isSaved) {
      await reference.delete();
    } else {
      await reference.set({
        'roomId': roomId,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }
}
