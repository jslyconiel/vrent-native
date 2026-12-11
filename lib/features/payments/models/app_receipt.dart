import 'package:cloud_firestore/cloud_firestore.dart';

import 'payment_money.dart';
import 'payment_types.dart';

class AppReceipt {
  final String id;
  final String receiptNumber;
  final String paymentId;
  final String bookingId;

  final String propertyId;
  final String propertyTitle;
  final String propertyAddress;
  final String city;

  final String renterId;
  final String renterName;
  final String ownerId;
  final String ownerName;

  final int amountCentavos;
  final String currency;

  final PaymentType paymentType;
  final PaymentMethod paymentMethod;

  final String billingPeriod;
  final String referenceNumber;
  final String issuedBy;

  final DateTime? issuedAt;

  const AppReceipt({
    required this.id,
    required this.receiptNumber,
    required this.paymentId,
    required this.bookingId,
    required this.propertyId,
    required this.propertyTitle,
    required this.propertyAddress,
    required this.city,
    required this.renterId,
    required this.renterName,
    required this.ownerId,
    required this.ownerName,
    required this.amountCentavos,
    required this.paymentType,
    required this.paymentMethod,
    required this.issuedBy,
    this.currency = 'PHP',
    this.billingPeriod = '',
    this.referenceNumber = '',
    this.issuedAt,
  });

  String get formattedAmount => PaymentMoney.format(amountCentavos);

  bool isParticipant(String userId) {
    return userId.isNotEmpty && (userId == renterId || userId == ownerId);
  }

  bool get isValid {
    return id.trim().isNotEmpty &&
        receiptNumber.trim().isNotEmpty &&
        paymentId.trim().isNotEmpty &&
        bookingId.trim().isNotEmpty &&
        propertyId.trim().isNotEmpty &&
        propertyTitle.trim().isNotEmpty &&
        propertyAddress.trim().isNotEmpty &&
        city == 'Oroquieta City' &&
        renterId.trim().isNotEmpty &&
        renterName.trim().isNotEmpty &&
        ownerId.trim().isNotEmpty &&
        ownerName.trim().isNotEmpty &&
        renterId != ownerId &&
        currency == PaymentMoney.currency &&
        PaymentMoney.isValidAmount(amountCentavos) &&
        paymentType != PaymentType.unknown &&
        paymentMethod != PaymentMethod.unknown &&
        (paymentMethod == PaymentMethod.cash ||
            referenceNumber.trim().isNotEmpty) &&
        (paymentType != PaymentType.monthlyRent ||
            RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(billingPeriod)) &&
        issuedBy == ownerId &&
        issuedAt != null;
  }

  static String _string(dynamic value) {
    return value is String ? value : '';
  }

  factory AppReceipt.fromMap(String id, Map<String, dynamic> data) {
    return AppReceipt(
      id: id,
      receiptNumber: _string(data['receiptNumber']),
      paymentId: _string(data['paymentId']),
      bookingId: _string(data['bookingId']),
      propertyId: _string(data['propertyId']),
      propertyTitle: _string(data['propertyTitle']),
      propertyAddress: _string(data['propertyAddress']),
      city: _string(data['city']),
      renterId: _string(data['renterId']),
      renterName: _string(data['renterName']),
      ownerId: _string(data['ownerId']),
      ownerName: _string(data['ownerName']),
      amountCentavos: data['amountCentavos'] is int
          ? data['amountCentavos'] as int
          : 0,
      currency: _string(data['currency']),
      paymentType: PaymentType.fromValue(data['paymentType']),
      paymentMethod: PaymentMethod.fromValue(data['paymentMethod']),
      billingPeriod: _string(data['billingPeriod']),
      referenceNumber: _string(data['referenceNumber']),
      issuedBy: _string(data['issuedBy']),
      issuedAt: data['issuedAt'] is Timestamp
          ? (data['issuedAt'] as Timestamp).toDate()
          : null,
    );
  }
}
