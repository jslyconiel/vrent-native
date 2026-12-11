import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/property_media.dart';

class PropertyMediaRepository {
  final FirebaseFirestore _db;

  PropertyMediaRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  // ========================================
  // PROPERTY MEDIA COLLECTION
  // ========================================

  CollectionReference<Map<String, dynamic>> _collection(String propertyId) {
    _validateId(propertyId);

    return _db.collection('rooms').doc(propertyId).collection('media');
  }

  void _validateId(String value) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(value)) {
      throw ArgumentError('Invalid document ID.');
    }
  }

  // ========================================
  // CONVERT FIRESTORE DOCUMENTS
  // ========================================

  List<PropertyMedia> _parseDocuments(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final items = snapshot.docs
        .map((doc) => PropertyMedia.fromMap(doc.id, doc.data()))
        .toList();

    items.sort((first, second) {
      final coverComparison = (second.isCover ? 1 : 0).compareTo(
        first.isCover ? 1 : 0,
      );

      if (coverComparison != 0) {
        return coverComparison;
      }

      final orderComparison = first.sortOrder.compareTo(second.sortOrder);

      if (orderComparison != 0) {
        return orderComparison;
      }

      return first.id.compareTo(second.id);
    });

    return List.unmodifiable(items);
  }

  // ========================================
  // OWNER: WATCH ALL PROPERTY MEDIA
  // ========================================

  Stream<List<PropertyMedia>> watchOwnerMedia(String propertyId) {
    return _collection(propertyId).snapshots().map(_parseDocuments);
  }

  // ========================================
  // RENTER: WATCH READY MEDIA ONLY
  // ========================================

  Stream<List<PropertyMedia>> watchReadyMedia(String propertyId) {
    return _collection(propertyId)
        .where('status', isEqualTo: 'ready')
        .snapshots()
        .map(_parseDocuments);
  }

  // ========================================
  // GET ALL OWNER MEDIA
  // ========================================

  Future<List<PropertyMedia>> getOwnerMedia(String propertyId) async {
    final snapshot = await _collection(propertyId).get();

    return _parseDocuments(snapshot);
  }

  // ========================================
  // GET READY MEDIA
  // ========================================

  Future<List<PropertyMedia>> getReadyMedia(String propertyId) async {
    final snapshot = await _collection(propertyId)
        .where('status', isEqualTo: 'ready')
        .get();

    return _parseDocuments(snapshot);
  }

  // ========================================
  // WATCH INDIVIDUAL MEDIA
  // ========================================

  Stream<PropertyMedia?> watchMedia({
    required String propertyId,
    required String mediaId,
  }) {
    _validateId(mediaId);

    return _collection(propertyId).doc(mediaId).snapshots().map((snapshot) {
      final data = snapshot.data();

      if (!snapshot.exists || data == null) {
        return null;
      }

      return PropertyMedia.fromMap(snapshot.id, data);
    });
  }

  // ========================================
  // GET INDIVIDUAL MEDIA
  // ========================================

  Future<PropertyMedia?> getMedia({
    required String propertyId,
    required String mediaId,
  }) async {
    _validateId(mediaId);

    final snapshot = await _collection(propertyId).doc(mediaId).get();

    final data = snapshot.data();

    if (!snapshot.exists || data == null) {
      return null;
    }

    return PropertyMedia.fromMap(snapshot.id, data);
  }
}
