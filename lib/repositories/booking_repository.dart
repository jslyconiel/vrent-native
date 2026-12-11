import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/config/booking_config.dart';
import '../models/booking_request.dart';

// ==========================================
// BOOKING REPOSITORY
// ==========================================

class BookingRepository {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ==========================================
  // FIRESTORE COLLECTIONS
  // ==========================================

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _db.collection(BookingConfig.collectionName);

  CollectionReference<Map<String, dynamic>> get _rooms =>
      _db.collection('rooms');

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  DocumentReference<Map<String, dynamic>> _lockReference({
    required String roomId,
    required String renterId,
  }) {
    return _db
        .collection('booking_locks')
        .doc(roomId)
        .collection('renters')
        .doc(renterId);
  }

  // ==========================================
  // AUTHENTICATION
  // ==========================================

  String get _uid {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in to continue.');
    }

    if (!user.emailVerified) {
      throw StateError('Please verify your email address first.');
    }

    return user.uid;
  }

  // ==========================================
  // BOOKING STREAM HELPER
  // ==========================================

  List<BookingRequest> _parseBookings(
    QuerySnapshot<Map<String, dynamic>> snapshot,
  ) {
    final bookings = snapshot.docs
        .map((document) => BookingRequest.fromMap(document.id, document.data()))
        .toList();

    final fallback = DateTime.utc(1970);

    bookings.sort(
      (a, b) => (b.createdAt ?? fallback).compareTo(a.createdAt ?? fallback),
    );

    return bookings;
  }

  // ==========================================
  // WATCH RENTER BOOKINGS
  // ==========================================

  Stream<List<BookingRequest>> watchRenterBookings() {
    final uid = _uid;

    return _bookings
        .where('renterId', isEqualTo: uid)
        .snapshots()
        .map(_parseBookings);
  }

  // ==========================================
  // WATCH OWNER APPLICATIONS
  // ==========================================

  Stream<List<BookingRequest>> watchOwnerBookings() {
    final uid = _uid;

    return _bookings
        .where('ownerId', isEqualTo: uid)
        .snapshots()
        .map(_parseBookings);
  }

  // ==========================================
  // WATCH ALL BOOKINGS
  // ADMIN AND SUPER ADMIN ONLY
  // ==========================================

  Stream<List<BookingRequest>> watchAllBookings() async* {
    final uid = _uid;

    final profile = await _users
        .doc(uid)
        .get(const GetOptions(source: Source.server));

    final data = profile.data();

    if (data == null ||
        data['isSuspended'] != false ||
        !['admin', 'super_admin'].contains(data['role'])) {
      throw StateError('Administrator access is required.');
    }

    yield* _bookings.snapshots().map(_parseBookings);
  }

  // ==========================================
  // WATCH SINGLE BOOKING
  // ==========================================

  Stream<BookingRequest?> watchBooking(String bookingId) {
    _uid;

    return _bookings.doc(bookingId).snapshots().map((snapshot) {
      final data = snapshot.data();

      if (data == null) {
        return null;
      }

      return BookingRequest.fromMap(snapshot.id, data);
    });
  }

  // ==========================================
  // GET SINGLE BOOKING
  // ==========================================

  Future<BookingRequest?> getBooking(String bookingId) async {
    _uid;

    final snapshot = await _bookings
        .doc(bookingId)
        .get(const GetOptions(source: Source.server));

    final data = snapshot.data();

    if (data == null) {
      return null;
    }

    return BookingRequest.fromMap(snapshot.id, data);
  }

  // ==========================================
  // CHECK EXISTING OPEN APPLICATION
  // ==========================================

  Future<bool> hasOpenBooking(String roomId) async {
    final uid = _uid;

    final snapshot = await _lockReference(
      roomId: roomId,
      renterId: uid,
    ).get(const GetOptions(source: Source.server));

    return snapshot.exists;
  }

  // ==========================================
  // SUBMIT BOOKING APPLICATION
  // ==========================================

  Future<String> submitBooking({
    required String roomId,
    required DateTime moveInDate,
    required int durationMonths,
    String message = '',
  }) async {
    final uid = _uid;

    final normalizedDate = BookingConfig.normalizeDate(moveInDate);

    final cleanMessage = message.trim();

    if (!BookingConfig.isValidMoveInDate(normalizedDate)) {
      throw StateError('Please select a valid move-in date.');
    }

    if (!BookingConfig.isValidMessage(cleanMessage)) {
      throw StateError('The application message is too long.');
    }

    final bookingReference = _bookings.doc();

    final roomReference = _rooms.doc(roomId);

    final renterReference = _users.doc(uid);

    final lockReference = _lockReference(roomId: roomId, renterId: uid);

    await _db.runTransaction<void>((transaction) async {
      // Complete all reads before writing.

      final renterSnapshot = await transaction.get(renterReference);

      final roomSnapshot = await transaction.get(roomReference);

      final lockSnapshot = await transaction.get(lockReference);

      final renter = renterSnapshot.data();

      final room = roomSnapshot.data();

      // Validate renter account.

      if (renter == null ||
          renter['role'] != 'renter' ||
          renter['isSuspended'] != false) {
        throw StateError(
          'Only active renter accounts can '
          'submit booking applications.',
        );
      }

      // Validate property.

      if (room == null) {
        throw StateError('This property no longer exists.');
      }

      if (room['isPublished'] != true || room['isRestricted'] == true) {
        throw StateError('This property is currently unavailable.');
      }

      if (room['ownerId'] == uid) {
        throw StateError('You cannot book your own property.');
      }

      final availableSlots = room['slotsAvailable'];

      if (availableSlots is! int || availableSlots <= 0) {
        throw StateError('There are no available slots.');
      }

      // Prevent duplicate applications.

      if (lockSnapshot.exists) {
        throw StateError(
          'You already have an open application '
          'for this property.',
        );
      }

      // Validate minimum rental duration.

      final minimumStay = room['minimumStayMonths'];

      if (minimumStay is! int ||
          !BookingConfig.isValidDuration(
            duration: durationMonths,
            propertyMinimumStay: minimumStay,
          )) {
        throw StateError(
          'The selected rental duration does not '
          'meet the property requirements.',
        );
      }

      // Read the actual listing price.

      final price = room['price'];

      if (price is! num || !price.isFinite || price <= 0) {
        throw StateError('The property has an invalid rental price.');
      }

      // Create a snapshot of the listing.

      final booking = BookingRequest(
        id: bookingReference.id,

        roomId: roomId,

        roomTitle: _requiredString(room, 'title'),

        roomType: _requiredString(room, 'type'),

        roomLocation: _requiredString(room, 'location'),

        roomImageUrl: room['imageUrl']?.toString() ?? '',

        ownerId: _requiredString(room, 'ownerId'),

        ownerName: _requiredString(room, 'ownerName'),

        renterId: uid,

        renterName: _requiredString(renter, 'fullName'),

        monthlyRent: price.toDouble(),

        moveInDate: normalizedDate,

        durationMonths: durationMonths,

        message: cleanMessage,

        status: BookingStatus.pending,
      );

      // Create booking and duplicate lock
      // in the same atomic transaction.

      transaction.set(bookingReference, {
        ...booking.toMap(),

        'createdAt': FieldValue.serverTimestamp(),

        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.set(lockReference, {
        'bookingId': bookingReference.id,

        'roomId': roomId,

        'renterId': uid,

        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    return bookingReference.id;
  }

  // ==========================================
  // CANCEL PENDING BOOKING
  // ==========================================

  Future<void> cancelBooking(String bookingId) async {
    final uid = _uid;

    final reference = _bookings.doc(bookingId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      final booking = _readBooking(snapshot);

      if (booking.renterId != uid) {
        throw StateError('You cannot cancel another renter’s booking.');
      }

      if (!booking.canCancel) {
        throw StateError('Only pending applications can be cancelled.');
      }

      final lock = _lockReference(
        roomId: booking.roomId,
        renterId: booking.renterId,
      );

      transaction.update(reference, {
        'status': BookingStatus.cancelled.value,

        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.delete(lock);
    });
  }

  // ==========================================
  // APPROVE BOOKING
  // RESERVE ONE AVAILABLE SLOT
  // ==========================================

  Future<void> approveBooking(String bookingId) async {
    final uid = _uid;

    final reference = _bookings.doc(bookingId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      final booking = _readBooking(snapshot);

      _requireOwner(booking, uid);

      if (!booking.canApprove) {
        throw StateError('This application is no longer pending.');
      }

      if (booking.moveInDate.isBefore(BookingConfig.today)) {
        throw StateError('The requested move-in date has passed.');
      }

      final ownerSnapshot = await transaction.get(_users.doc(uid));

      final owner = ownerSnapshot.data();

      if (owner == null ||
          owner['role'] != 'owner' ||
          owner['isVerified'] != true ||
          owner['isSuspended'] != false) {
        throw StateError('A verified owner account is required.');
      }

      final roomReference = _rooms.doc(booking.roomId);

      final roomSnapshot = await transaction.get(roomReference);

      final room = roomSnapshot.data();

      if (room == null) {
        throw StateError('Property not found.');
      }

      if (room['ownerId'] != uid) {
        throw StateError('You do not own this property.');
      }

      if (room['isPublished'] != true || room['isRestricted'] == true) {
        throw StateError('The property is unavailable for booking.');
      }

      final available = room['slotsAvailable'];
      final capacity = room['totalSlots'];

      if (available is! int ||
          capacity is! int ||
          available <= 0 ||
          available > capacity) {
        throw StateError('No valid available slots remain.');
      }

      // Update booking and room together.

      transaction.update(reference, {
        'status': BookingStatus.approved.value,

        'approvedAt': FieldValue.serverTimestamp(),

        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.update(roomReference, {
        'slotsAvailable': available - 1,

        'lastBookingId': bookingId,

        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // REJECT BOOKING
  // ==========================================

  Future<void> rejectBooking({
    required String bookingId,
    required String reason,
  }) async {
    final uid = _uid;

    final cleanReason = reason.trim();

    if (!BookingConfig.isValidDecisionReason(cleanReason)) {
      throw StateError(
        'Please provide a reason between '
        '5 and 500 characters.',
      );
    }

    final reference = _bookings.doc(bookingId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      final booking = _readBooking(snapshot);

      _requireOwner(booking, uid);

      if (!booking.canReject) {
        throw StateError('Only pending applications can be rejected.');
      }

      final lock = _lockReference(
        roomId: booking.roomId,
        renterId: booking.renterId,
      );

      transaction.update(reference, {
        'status': BookingStatus.rejected.value,

        'decisionReason': cleanReason,

        'updatedAt': FieldValue.serverTimestamp(),
      });

      transaction.delete(lock);
    });
  }

  // ==========================================
  // ACTIVATE TENANCY
  // ==========================================

  Future<void> activateTenancy(String bookingId) async {
    final uid = _uid;

    final reference = _bookings.doc(bookingId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      final booking = _readBooking(snapshot);

      _requireOwner(booking, uid);

      if (!booking.canActivate) {
        throw StateError('Only approved bookings can be activated.');
      }

      if (booking.moveInDate.isAfter(BookingConfig.today)) {
        throw StateError('The move-in date has not arrived yet.');
      }

      transaction.update(reference, {
        'status': BookingStatus.active.value,

        'activatedAt': FieldValue.serverTimestamp(),

        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // COMPLETE TENANCY
  // RELEASE ONE RESERVED SLOT
  // ==========================================

  Future<void> completeTenancy(String bookingId) async {
    final uid = _uid;

    final reference = _bookings.doc(bookingId);

    await _db.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(reference);

      final booking = _readBooking(snapshot);

      _requireOwner(booking, uid);

      if (!booking.canComplete) {
        throw StateError('Only active tenancies can be completed.');
      }

      final roomReference = _rooms.doc(booking.roomId);

      final roomSnapshot = await transaction.get(roomReference);

      final room = roomSnapshot.data();

      if (room == null) {
        throw StateError('The associated property was not found.');
      }

      if (room['ownerId'] != uid) {
        throw StateError('You do not own this property.');
      }

      final available = room['slotsAvailable'];
      final capacity = room['totalSlots'];

      if (available is! int ||
          capacity is! int ||
          available < 0 ||
          available >= capacity) {
        throw StateError(
          'The property availability is inconsistent. '
          'Please contact an administrator.',
        );
      }

      final lock = _lockReference(
        roomId: booking.roomId,
        renterId: booking.renterId,
      );

      // Complete booking.

      transaction.update(reference, {
        'status': BookingStatus.completed.value,

        'completedAt': FieldValue.serverTimestamp(),

        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Release reserved slot.

      transaction.update(roomReference, {
        'slotsAvailable': available + 1,

        'lastBookingId': bookingId,

        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Allow the renter to apply again.

      transaction.delete(lock);
    });
  }

  // ==========================================
  // INTERNAL VALIDATION HELPERS
  // ==========================================

  BookingRequest _readBooking(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data();

    if (data == null) {
      throw StateError('Booking request not found.');
    }

    return BookingRequest.fromMap(snapshot.id, data);
  }

  void _requireOwner(BookingRequest booking, String uid) {
    if (booking.ownerId != uid) {
      throw StateError('You cannot manage another owner’s booking.');
    }
  }

  String _requiredString(Map<String, dynamic> data, String key) {
    final value = data[key];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Invalid or missing information: $key');
    }

    return value;
  }
}
