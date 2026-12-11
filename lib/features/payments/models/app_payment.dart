import 'package:cloud_firestore/cloud_firestore.dart';

import 'payment_types.dart';
import 'payment_money.dart';

class AppPayment {
  final String id;
  final String bookingId;
  final String propertyId;
  final String propertyTitle;
  final String renterId;
  final String renterName;
  final String ownerId;
  final String ownerName;

  final int amountCentavos;
  final String currency;

  final PaymentType type;
  final PaymentMethod method;
  final PaymentStatus status;

  final String billingPeriod;
  final String referenceNumber;
  final String rejectionReason;
  final String verifiedBy;
  final String receiptId;

  final DateTime? dueAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? submittedAt;
  final DateTime? verifiedAt;

  const AppPayment({
    required this.id,
    required this.bookingId,
    required this.propertyId,
    required this.propertyTitle,
    required this.renterId,
    required this.renterName,
    required this.ownerId,
    required this.ownerName,
    required this.amountCentavos,
    required this.type,
    this.currency = 'PHP',
    this.method = PaymentMethod.unknown,
    this.status = PaymentStatus.pending,
    this.billingPeriod = '',
    this.referenceNumber = '',
    this.rejectionReason = '',
    this.verifiedBy = '',
    this.receiptId = '',
    this.dueAt,
    this.createdAt,
    this.updatedAt,
    this.submittedAt,
    this.verifiedAt,
  });

  String get formattedAmount => PaymentMoney.format(amountCentavos);

  bool get isPending => status == PaymentStatus.pending;

  bool get isSubmitted => status == PaymentStatus.submitted;

  bool get isVerified => status == PaymentStatus.verified;

  bool get isRejected => status == PaymentStatus.rejected;

  bool get isCancelled => status == PaymentStatus.cancelled;

  bool get hasReceipt => isVerified && receiptId.isNotEmpty;

  bool get isOutstanding => isPending || isSubmitted || isRejected;

  bool isOverdueAt(DateTime now) {
    return isOutstanding && dueAt != null && dueAt!.isBefore(now);
  }

  bool get isOverdue => isOverdueAt(DateTime.now());

  bool isParticipant(String userId) {
    return userId.isNotEmpty && (userId == renterId || userId == ownerId);
  }

  bool get hasValidBillingPeriod {
    if (type != PaymentType.monthlyRent) {
      return billingPeriod.isEmpty ||
          RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(billingPeriod);
    }

    return RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(billingPeriod);
  }

  bool get isValid {
    if (id.trim().isEmpty ||
        bookingId.trim().isEmpty ||
        propertyId.trim().isEmpty ||
        propertyTitle.trim().isEmpty ||
        renterId.trim().isEmpty ||
        renterName.trim().isEmpty ||
        ownerId.trim().isEmpty ||
        ownerName.trim().isEmpty ||
        renterId == ownerId ||
        currency != PaymentMoney.currency ||
        !PaymentMoney.isValidAmount(amountCentavos) ||
        type == PaymentType.unknown ||
        status == PaymentStatus.unknown ||
        !hasValidBillingPeriod ||
        createdAt == null ||
        updatedAt == null) {
      return false;
    }

    if (updatedAt!.isBefore(createdAt!)) {
      return false;
    }

    if (submittedAt != null &&
        (submittedAt!.isBefore(createdAt!) ||
            submittedAt!.isAfter(updatedAt!))) {
      return false;
    }

    if (isSubmitted || isVerified || isRejected) {
      if (submittedAt == null || method == PaymentMethod.unknown) {
        return false;
      }

      if (method != PaymentMethod.cash && referenceNumber.trim().isEmpty) {
        return false;
      }
    }

    if (isVerified) {
      if (verifiedAt == null ||
          verifiedBy != ownerId ||
          receiptId.trim().isEmpty ||
          verifiedAt!.isBefore(submittedAt!) ||
          verifiedAt!.isAfter(updatedAt!)) {
        return false;
      }
    } else if (verifiedAt != null ||
        verifiedBy.isNotEmpty ||
        receiptId.isNotEmpty) {
      return false;
    }

    if (isRejected && rejectionReason.trim().isEmpty) {
      return false;
    }

    return true;
  }

  static String _string(dynamic value) {
    return value is String ? value : '';
  }

  static DateTime? _date(dynamic value) {
    return value is Timestamp ? value.toDate() : null;
  }

  factory AppPayment.fromMap(String id, Map<String, dynamic> data) {
    return AppPayment(
      id: id,
      bookingId: _string(data['bookingId']),
      propertyId: _string(data['propertyId']),
      propertyTitle: _string(data['propertyTitle']),
      renterId: _string(data['renterId']),
      renterName: _string(data['renterName']),
      ownerId: _string(data['ownerId']),
      ownerName: _string(data['ownerName']),
      amountCentavos: data['amountCentavos'] is int
          ? data['amountCentavos'] as int
          : 0,
      currency: _string(data['currency']),
      type: PaymentType.fromValue(data['type']),
      method: PaymentMethod.fromValue(data['method']),
      status: PaymentStatus.fromValue(data['status']),
      billingPeriod: _string(data['billingPeriod']),
      referenceNumber: _string(data['referenceNumber']),
      rejectionReason: _string(data['rejectionReason']),
      verifiedBy: _string(data['verifiedBy']),
      receiptId: _string(data['receiptId']),
      dueAt: _date(data['dueAt']),
      createdAt: _date(data['createdAt']),
      updatedAt: _date(data['updatedAt']),
      submittedAt: _date(data['submittedAt']),
      verifiedAt: _date(data['verifiedAt']),
    );
  }
}
