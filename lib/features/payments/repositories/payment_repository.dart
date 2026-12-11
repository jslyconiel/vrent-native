import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../config/payment_config.dart';
import '../models/app_payment.dart';
import '../models/app_receipt.dart';
import '../models/payment_types.dart';

class PaymentRepository {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  PaymentRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _payments =>
      _firestore.collection(PaymentConfig.paymentCollection);

  CollectionReference<Map<String, dynamic>> get _receipts =>
      _firestore.collection(PaymentConfig.receiptCollection);

  String _requireUserId() {
    final user = _auth.currentUser;

    if (user == null) {
      throw StateError('Authentication required.');
    }

    return user.uid;
  }

  void _ensureSession(String userId) {
    if (_auth.currentUser?.uid != userId) {
      throw StateError('Your session has changed.');
    }
  }

  void _validateId(String id) {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(id)) {
      throw ArgumentError('Invalid document reference.');
    }
  }

  void _validateLimit(int limit) {
    if (limit < 1 || limit > PaymentConfig.maximumLimit) {
      throw ArgumentError('Invalid query limit.');
    }
  }

  Future<String> _requireRole(String userId) async {
    _ensureSession(userId);

    final snapshot = await _firestore
        .collection('users')
        .doc(userId)
        .get(const GetOptions(source: Source.server));

    _ensureSession(userId);

    final data = snapshot.data();

    if (data == null || data['isSuspended'] != false) {
      throw StateError('Account unavailable.');
    }

    final role = data['role'];

    if (role != 'renter' && role != 'owner' && role != 'superAdmin') {
      throw StateError('Payment access denied.');
    }

    return role as String;
  }

  Future<void> _requireExpectedRole(String userId, String expectedRole) async {
    final role = await _requireRole(userId);

    if (role != expectedRole) {
      throw StateError('Payment access denied.');
    }
  }

  List<AppPayment> _parsePayments(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String userId,
    String role,
  ) {
    _ensureSession(userId);

    if (snapshot.metadata.isFromCache) {
      return const [];
    }

    return snapshot.docs
        .map((doc) => AppPayment.fromMap(doc.id, doc.data()))
        .where((payment) {
          if (!payment.isValid) return false;

          if (role == 'renter') {
            return payment.renterId == userId;
          }

          if (role == 'owner') {
            return payment.ownerId == userId;
          }

          return role == 'superAdmin';
        })
        .toList(growable: false);
  }

  List<AppReceipt> _parseReceipts(
    QuerySnapshot<Map<String, dynamic>> snapshot,
    String userId,
    String role,
  ) {
    _ensureSession(userId);

    if (snapshot.metadata.isFromCache) {
      return const [];
    }

    return snapshot.docs
        .map((doc) => AppReceipt.fromMap(doc.id, doc.data()))
        .where((receipt) {
          if (!receipt.isValid) return false;

          if (role == 'renter') {
            return receipt.renterId == userId;
          }

          if (role == 'owner') {
            return receipt.ownerId == userId;
          }

          return role == 'superAdmin';
        })
        .toList(growable: false);
  }

  Stream<List<AppPayment>> watchRenterPayments({
    int limit = PaymentConfig.initialLimit,
  }) async* {
    final userId = _requireUserId();

    _validateLimit(limit);

    await _requireExpectedRole(userId, 'renter');

    yield* _payments
        .where('renterId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _parsePayments(snapshot, userId, 'renter'));
  }

  Stream<List<AppPayment>> watchOwnerPayments({
    PaymentStatus? status,
    int limit = PaymentConfig.initialLimit,
  }) async* {
    final userId = _requireUserId();

    _validateLimit(limit);

    await _requireExpectedRole(userId, 'owner');

    Query<Map<String, dynamic>> query = _payments.where(
      'ownerId',
      isEqualTo: userId,
    );

    if (status != null) {
      if (status == PaymentStatus.unknown) {
        throw ArgumentError('Invalid payment status.');
      }

      query = query.where('status', isEqualTo: status.name);
    }

    yield* query
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _parsePayments(snapshot, userId, 'owner'));
  }

  Stream<List<AppPayment>> watchRenterOutstanding({
    int limit = PaymentConfig.initialLimit,
  }) async* {
    final userId = _requireUserId();

    _validateLimit(limit);

    await _requireExpectedRole(userId, 'renter');

    yield* _payments
        .where('renterId', isEqualTo: userId)
        .where(
          'status',
          whereIn: [
            PaymentStatus.pending.name,
            PaymentStatus.submitted.name,
            PaymentStatus.rejected.name,
          ],
        )
        .orderBy('dueAt')
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _parsePayments(snapshot, userId, 'renter'));
  }

  Stream<List<AppPayment>> watchOwnerPendingVerification({
    int limit = PaymentConfig.initialLimit,
  }) {
    return watchOwnerPayments(status: PaymentStatus.submitted, limit: limit);
  }

  Stream<List<AppPayment>> watchPropertyPayments({
    required String propertyId,
    int limit = PaymentConfig.initialLimit,
  }) async* {
    final userId = _requireUserId();

    _validateId(propertyId);
    _validateLimit(limit);

    await _requireExpectedRole(userId, 'owner');

    yield* _payments
        .where('ownerId', isEqualTo: userId)
        .where('propertyId', isEqualTo: propertyId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _parsePayments(snapshot, userId, 'owner'));
  }

  Stream<List<AppPayment>> watchBookingPayments({
    required String bookingId,
    int limit = PaymentConfig.initialLimit,
  }) async* {
    final userId = _requireUserId();

    _validateId(bookingId);
    _validateLimit(limit);

    final role = await _requireRole(userId);

    if (role != 'renter' && role != 'owner') {
      throw StateError('Participant access required.');
    }

    final participantField = role == 'renter' ? 'renterId' : 'ownerId';

    yield* _payments
        .where(participantField, isEqualTo: userId)
        .where('bookingId', isEqualTo: bookingId)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _parsePayments(snapshot, userId, role));
  }

  Stream<List<AppReceipt>> watchRenterReceipts({
    int limit = PaymentConfig.initialLimit,
  }) async* {
    final userId = _requireUserId();

    _validateLimit(limit);

    await _requireExpectedRole(userId, 'renter');

    yield* _receipts
        .where('renterId', isEqualTo: userId)
        .orderBy('issuedAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _parseReceipts(snapshot, userId, 'renter'));
  }

  Stream<List<AppReceipt>> watchOwnerReceipts({
    int limit = PaymentConfig.initialLimit,
  }) async* {
    final userId = _requireUserId();

    _validateLimit(limit);

    await _requireExpectedRole(userId, 'owner');

    yield* _receipts
        .where('ownerId', isEqualTo: userId)
        .orderBy('issuedAt', descending: true)
        .limit(limit)
        .snapshots(includeMetadataChanges: true)
        .map((snapshot) => _parseReceipts(snapshot, userId, 'owner'));
  }

  Future<AppPayment?> getPayment(String paymentId) async {
    final userId = _requireUserId();

    _validateId(paymentId);

    final role = await _requireRole(userId);

    final snapshot = await _payments
        .doc(paymentId)
        .get(const GetOptions(source: Source.server));

    _ensureSession(userId);

    final data = snapshot.data();

    if (data == null) return null;

    final payment = AppPayment.fromMap(snapshot.id, data);

    if (!payment.isValid) {
      throw StateError('Invalid payment record.');
    }

    if (role != 'superAdmin' &&
        !(role == 'renter' && payment.renterId == userId) &&
        !(role == 'owner' && payment.ownerId == userId)) {
      throw StateError('Payment access denied.');
    }

    return payment;
  }

  Future<AppReceipt?> getReceipt(String receiptId) async {
    final userId = _requireUserId();

    _validateId(receiptId);

    final role = await _requireRole(userId);

    final snapshot = await _receipts
        .doc(receiptId)
        .get(const GetOptions(source: Source.server));

    _ensureSession(userId);

    final data = snapshot.data();

    if (data == null) return null;

    final receipt = AppReceipt.fromMap(snapshot.id, data);

    if (!receipt.isValid) {
      throw StateError('Invalid receipt record.');
    }

    if (role != 'superAdmin' &&
        !(role == 'renter' && receipt.renterId == userId) &&
        !(role == 'owner' && receipt.ownerId == userId)) {
      throw StateError('Receipt access denied.');
    }

    return receipt;
  }

  static int loadedOutstandingTotal(Iterable<AppPayment> payments) {
    return payments
        .where((payment) => payment.isValid && payment.isOutstanding)
        .fold<int>(0, (total, payment) => total + payment.amountCentavos);
  }

  static int loadedVerifiedTotal(Iterable<AppPayment> payments) {
    return payments
        .where((payment) => payment.isValid && payment.isVerified)
        .fold<int>(0, (total, payment) => total + payment.amountCentavos);
  }

  static int loadedOverdueTotal(
    Iterable<AppPayment> payments, {
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();

    return payments
        .where((payment) => payment.isValid && payment.isOverdueAt(currentTime))
        .fold<int>(0, (total, payment) => total + payment.amountCentavos);
  }
}
