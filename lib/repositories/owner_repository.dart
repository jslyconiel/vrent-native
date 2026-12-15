import 'package:cloud_firestore/cloud_firestore.dart' hide GeoPoint;
import 'package:firebase_auth/firebase_auth.dart';

import '../models/room.dart';
import '../features/maps/models/geo_point.dart';
import '../features/maps/services/property_location_policy.dart';
import '../features/maps/data/oroquieta_city_boundary.dart';
import '../features/maps/services/city_boundary_validator.dart';

class OwnerRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  final PropertyLocationPolicy _locationPolicy = const PropertyLocationPolicy();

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
  // LOCATION VALIDATION
  // ==========================================

  GeoPoint? _getLocation(Room room) {
    final point = GeoPoint(latitude: room.latitude, longitude: room.longitude);

    return point.hasLocation ? point : null;
  }

  void _validateDraftLocation(Room room) {
    final error = _locationPolicy.validateAddress(
      city: room.city,
      barangay: room.barangay,
      street: room.location,
    );

    if (error != null) {
      throw StateError(error);
    }

    // Draft properties may have no map pin.
    if (room.latitude == 0 && room.longitude == 0) {
      return;
    }

    final point = _getLocation(room);

    if (point == null) {
      throw StateError('Invalid property coordinates.');
    }

    final status = OroquietaCityBoundary.validate(point);

    if (status == CityBoundaryStatus.outside) {
      throw StateError(
        'VRent only supports properties within '
        'Oroquieta City, Misamis Occidental.',
      );
    }

    if (status == CityBoundaryStatus.invalidCoordinates) {
      throw StateError('Invalid property coordinates.');
    }

    // Unverified geographic locations may remain drafts.
    // Publication requires successful verification.
  }

  void _validatePublication(Room room) {
    if (room.city != 'Oroquieta City') {
      throw StateError(
        'VRent only supports properties within '
        'Oroquieta City, Misamis Occidental.',
      );
    }

    if (room.barangay.trim().isEmpty || room.barangay.length > 100) {
      throw StateError('Enter a valid barangay.');
    }

    if (room.location.trim().isEmpty || room.location.length > 250) {
      throw StateError('Enter a valid property address.');
    }

    if (_getLocation(room) == null) {
      throw StateError('Select a valid property location on the map.');
    }

    // Authoritative geographic verification is enforced
    // by the backend and Firestore security rules.
  }

  // ==========================================
  // CAPACITY VALIDATION
  // ==========================================

  void _validateCapacity(Room room) {
    if (room.totalSlots < 1 || room.totalSlots > 10000) {
      throw StateError('Invalid property capacity.');
    }

    if (room.slotsAvailable < 0 || room.slotsAvailable > room.totalSlots) {
      throw StateError('Invalid available spaces.');
    }
  }

  // ==========================================
  // PROPERTY INFORMATION VALIDATION
  // ==========================================

  void _validatePropertyInformation(Room room) {
    if (room.title.trim().isEmpty || room.title.trim().length > 150) {
      throw StateError('Enter a valid property name.');
    }

    if (!room.price.isFinite || room.price <= 0 || room.price > 1000000) {
      throw StateError('Enter a valid monthly rent.');
    }

    if (room.description.trim().isEmpty ||
        room.description.trim().length > 10000) {
      throw StateError('Enter a valid property description.');
    }

    if (room.minimumStayMonths < 1 || room.minimumStayMonths > 120) {
      throw StateError('Invalid minimum stay duration.');
    }

    if (room.amenities.length > 100) {
      throw StateError('A maximum of 100 amenities is allowed.');
    }

    if (room.rules.length > 100) {
      throw StateError('A maximum of 100 house rules is allowed.');
    }
  }

  // ==========================================
  // PREPARE OWNER-EDITABLE DATA
  // ==========================================

  Map<String, dynamic> _editableData(Room room) {
    final data = room.toMap();

    data['title'] = room.title.trim();

    data['city'] = _locationPolicy.normalizeCity(room.city);

    data['barangay'] = _locationPolicy.normalizeBarangay(room.barangay);

    data['location'] = room.location.trim();

    data['description'] = room.description.trim();

    // Administrative fields must never be overwritten
    // by ordinary owner edits.
    data.remove('isRestricted');
    data.remove('moderationReason');
    data.remove('moderatedBy');
    data.remove('moderatedAt');
    data.remove('lastAdminActionId');

    return data;
  }

  // ==========================================
  // WATCH OWNER PROPERTIES
  // ==========================================

  Stream<List<Room>> watchProperties() {
    final uid = _uid;

    return _rooms.where('ownerId', isEqualTo: uid).snapshots().map((snapshot) {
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

  Future<String> saveProperty({
    required Room room,
    required bool editing,
  }) async {
    final uid = _uid;
    final authUser = _auth.currentUser;

    if (authUser == null) {
      throw StateError('Authentication is required.');
    }

    await authUser.reload();
    await authUser.getIdToken(true);

    if (!authUser.emailVerified) {
      throw StateError(
        'Verify your email address before saving properties.',
      );
    }

    if (room.ownerId != uid) {
      throw StateError('You cannot manage another owner\'s property.');
    }

    _validatePropertyInformation(room);

    _validateDraftLocation(room);

    if (editing) {
      await _updateProperty(room: room, uid: uid);

      return room.id;
    }

    return _createProperty(room: room, uid: uid);
  }

  // ==========================================
  // CREATE PROPERTY DRAFT
  // ==========================================

  Future<String> _createProperty({
    required Room room,
    required String uid,
  }) async {
    _validateCapacity(room);

    if (room.slotsAvailable != room.totalSlots) {
      throw StateError(
        'A new property must start with '
        'all spaces available.',
      );
    }

    await _validateBranchParent(room: room, uid: uid);

    final data = _editableData(room);

    // Create the document reference first using doc().
    final reference = _rooms.doc();

    // Perform a single set() operation with all required fields.
    // mainPropertyId is set directly: for normal properties use the generated ID,
    // for branch properties use the parent property ID from the room model.
    await reference.set({
      ...data,

      'ownerId': uid,

      // New properties start with full availability.
      'totalSlots': room.totalSlots,
      'slotsAvailable': room.totalSlots,

      // Proximity values must not be fabricated.
      'distanceKm': 0,
      'walkingMinutes': 0,

      // Every new property starts as a draft.
      'isPublished': false,
      'isRestricted': false,

      // Main property ID:
      // - For branch properties: the parent property ID (known before creation).
      // - For normal properties: the generated document ID.
      'mainPropertyId': room.isBranch ? room.mainPropertyId : reference.id,

      // Timestamps.
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final saved = await reference.get();

    if (!saved.exists ||
        saved.id != reference.id ||
        saved.data()?['ownerId'] != uid) {
      throw StateError(
        'The property was not confirmed in Firestore after saving.',
      );
    }

    return reference.id;
  }

  Future<void> _validateBranchParent({
    required Room room,
    required String uid,
  }) async {
    if (!room.isBranch) return;

    final parentId = room.mainPropertyId.trim();

    if (parentId.isEmpty || parentId.contains('/')) {
      throw StateError('Select a valid main property for this branch.');
    }

    if (room.branchNumber < 2) {
      throw StateError('Branch property number must be at least 2.');
    }

    final parent = await _rooms.doc(parentId).get();

    if (!parent.exists) {
      throw StateError('The selected main property does not exist.');
    }

    final data = parent.data();

    if (data == null ||
        data['ownerId'] != uid ||
        data['isBranch'] == true) {
      throw StateError(
        'The selected main property must belong to you and cannot be a branch.',
      );
    }
  }

  // ==========================================
  // UPDATE EXISTING PROPERTY
  // ==========================================

  Future<void> _updateProperty({
    required Room room,
    required String uid,
  }) async {
    final roomId = room.id.trim();

    if (roomId.isEmpty || roomId.contains('/')) {
      throw StateError('Invalid property ID.');
    }

    final reference = _rooms.doc(roomId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      if (!snapshot.exists) {
        throw StateError('Property not found.');
      }

      final data = snapshot.data();

      if (data == null) {
        throw StateError('Property information is unavailable.');
      }

      if (data['ownerId'] != uid) {
        throw StateError('Permission denied.');
      }

      if (data['isRestricted'] == true) {
        throw StateError(
          'Restricted properties cannot be edited. '
          'Please contact an administrator.',
        );
      }

      final current = Room.fromMap(snapshot.id, data);

      // Validate current database capacity rather than
      // potentially outdated values from the owner form.
      _validateCapacity(current);

      final updates = _editableData(room);

      final locationChanged =
          updates['city'] != data['city'] ||
          updates['barangay'] != data['barangay'] ||
          updates['location'] != data['location'] ||
          updates['latitude'] != data['latitude'] ||
          updates['longitude'] != data['longitude'];

      if (current.isPublished && !locationChanged) {
        _validatePublication(room);
      }

      // Protect ownership information.
      updates.remove('ownerId');
      updates.remove('ownerName');
      updates.remove('ownerVerified');

      // Protect publication status.
      updates.remove('isPublished');

      // A changed location must be verified again.
      if (locationChanged && current.isPublished) {
        updates['isPublished'] = false;
      }

      // Protect booking-managed capacity.
      updates.remove('totalSlots');
      updates.remove('slotsAvailable');

      // Protect system-managed proximity values.
      updates.remove('distanceKm');
      updates.remove('walkingMinutes');

      transaction.update(reference, {
        ...updates,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // PUBLISH OR UNPUBLISH PROPERTY
  // ==========================================

  Future<void> setPublished(String roomId, bool published) async {
    final uid = _uid;

    final id = roomId.trim();

    if (id.isEmpty || id.contains('/')) {
      throw StateError('Invalid property ID.');
    }

    final reference = _rooms.doc(id);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      if (!snapshot.exists) {
        throw StateError('Property not found.');
      }

      final data = snapshot.data();

      if (data == null) {
        throw StateError('Property information is unavailable.');
      }

      if (data['ownerId'] != uid) {
        throw StateError('You cannot manage another owner\'s property.');
      }

      if (published) {
        if (data['isRestricted'] == true) {
          throw StateError(
            'This property has been restricted by an '
            'administrator and cannot be published.',
          );
        }

        final room = Room.fromMap(snapshot.id, data);

        _validatePropertyInformation(room);

        _validateCapacity(room);

        _validatePublication(room);
      }

      // Unpublishing remains possible even if
      // geographic verification is unavailable.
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
    final id = roomId.trim();

    if (id.isEmpty || id.contains('/')) {
      throw StateError('Invalid property ID.');
    }

    final bookings = await _db
        .collection('booking_requests')
        .where('ownerId', isEqualTo: uid)
        .where('roomId', isEqualTo: id)
        .limit(100)
        .get(const GetOptions(source: Source.server));

    final hasOpenBooking = bookings.docs.any((booking) {
      final status = booking.data()['status'];
      return status == 'pending' ||
          status == 'approved' ||
          status == 'active';
    });

    if (hasOpenBooking) {
      throw StateError(
        'This property has pending or active bookings '
        'and cannot be deleted yet.',
      );
    }

    final reference = _rooms.doc(id);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      if (!snapshot.exists) {
        throw StateError('Property not found.');
      }

      final data = snapshot.data();

      if (data == null) {
        throw StateError('Property information is unavailable.');
      }

      if (data['ownerId'] != uid) {
        throw StateError('You cannot delete another owner\'s property.');
      }

      final totalSlots = data['totalSlots'];
      final slotsAvailable = data['slotsAvailable'];

      if (totalSlots is int &&
          slotsAvailable is int &&
          slotsAvailable != totalSlots) {
        throw StateError(
          'Properties with occupied spaces cannot be deleted.',
        );
      }

      transaction.delete(reference);
    });
  }
}
