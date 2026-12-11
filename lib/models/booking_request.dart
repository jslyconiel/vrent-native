import 'package:cloud_firestore/cloud_firestore.dart';

// ==========================================
// BOOKING STATUS
// ==========================================

enum BookingStatus { pending, approved, rejected, cancelled, active, completed }

extension BookingStatusExtension on BookingStatus {
  String get value {
    return name;
  }

  String get label {
    return switch (this) {
      BookingStatus.pending => 'Pending review',
      BookingStatus.approved => 'Approved',
      BookingStatus.rejected => 'Rejected',
      BookingStatus.cancelled => 'Cancelled',
      BookingStatus.active => 'Active tenancy',
      BookingStatus.completed => 'Completed',
    };
  }

  bool get isFinal {
    return this == BookingStatus.rejected ||
        this == BookingStatus.cancelled ||
        this == BookingStatus.completed;
  }

  bool get reservesSlot {
    return this == BookingStatus.approved || this == BookingStatus.active;
  }
}

// ==========================================
// BOOKING REQUEST MODEL
// ==========================================

class BookingRequest {
  final String id;

  // Property information.
  final String roomId;
  final String roomTitle;
  final String roomType;
  final String roomLocation;
  final String roomImageUrl;

  // Property owner information.
  final String ownerId;
  final String ownerName;

  // Renter information.
  final String renterId;
  final String renterName;

  // Rental information.
  final double monthlyRent;
  final DateTime moveInDate;
  final int durationMonths;

  // Application information.
  final String message;
  final BookingStatus status;
  final String decisionReason;

  // Timestamps.
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? approvedAt;
  final DateTime? activatedAt;
  final DateTime? completedAt;

  const BookingRequest({
    required this.id,
    required this.roomId,
    required this.roomTitle,
    required this.roomType,
    required this.roomLocation,
    required this.ownerId,
    required this.ownerName,
    required this.renterId,
    required this.renterName,
    required this.monthlyRent,
    required this.moveInDate,
    required this.durationMonths,
    this.roomImageUrl = '',
    this.message = '',
    this.status = BookingStatus.pending,
    this.decisionReason = '',
    this.createdAt,
    this.updatedAt,
    this.approvedAt,
    this.activatedAt,
    this.completedAt,
  });

  // ==========================================
  // BOOKING INFORMATION
  // ==========================================

  String get statusLabel => status.label;

  bool get isPending => status == BookingStatus.pending;

  bool get isApproved => status == BookingStatus.approved;

  bool get isRejected => status == BookingStatus.rejected;

  bool get isCancelled => status == BookingStatus.cancelled;

  bool get isActive => status == BookingStatus.active;

  bool get isCompleted => status == BookingStatus.completed;

  bool get isFinal => status.isFinal;

  bool get reservesSlot => status.reservesSlot;

  bool get canCancel => isPending;

  bool get canApprove => isPending;

  bool get canReject => isPending;

  bool get canActivate => isApproved;

  bool get canComplete => isActive;

  // Estimated base rent for the entire duration.
  // Deposits and utilities are not included.
  double get estimatedTotalRent {
    return monthlyRent * durationMonths;
  }

  // ==========================================
  // ESTIMATED RENTAL END DATE
  // ==========================================

  DateTime get estimatedEndDate {
    final targetMonth = DateTime.utc(
      moveInDate.year,
      moveInDate.month + durationMonths,
      1,
    );

    final lastDay = DateTime.utc(
      targetMonth.year,
      targetMonth.month + 1,
      0,
    ).day;

    final targetDay = moveInDate.day > lastDay ? lastDay : moveInDate.day;

    return DateTime.utc(targetMonth.year, targetMonth.month, targetDay);
  }

  // ==========================================
  // STATUS TRANSITION VALIDATION
  // ==========================================

  bool canTransitionTo(BookingStatus nextStatus) {
    return switch (status) {
      BookingStatus.pending =>
        nextStatus == BookingStatus.approved ||
            nextStatus == BookingStatus.rejected ||
            nextStatus == BookingStatus.cancelled,

      BookingStatus.approved => nextStatus == BookingStatus.active,

      BookingStatus.active => nextStatus == BookingStatus.completed,

      BookingStatus.rejected ||
      BookingStatus.cancelled ||
      BookingStatus.completed => false,
    };
  }

  // ==========================================
  // FIRESTORE DESERIALIZATION
  // ==========================================

  factory BookingRequest.fromMap(String id, Map<String, dynamic> data) {
    final status = switch (data['status']) {
      'pending' => BookingStatus.pending,
      'approved' => BookingStatus.approved,
      'rejected' => BookingStatus.rejected,
      'cancelled' => BookingStatus.cancelled,
      'active' => BookingStatus.active,
      'completed' => BookingStatus.completed,
      _ => throw StateError('Invalid booking status.'),
    };

    final moveInDate = _readDate(data['moveInDate']);

    if (moveInDate == null) {
      throw StateError('Invalid booking move-in date.');
    }

    final monthlyRent = data['monthlyRent'];
    final durationMonths = data['durationMonths'];

    if (monthlyRent is! num || !monthlyRent.isFinite || monthlyRent <= 0) {
      throw StateError('Invalid monthly rental price.');
    }

    if (durationMonths is! int || durationMonths < 1 || durationMonths > 120) {
      throw StateError('Invalid rental duration.');
    }

    return BookingRequest(
      id: id,

      roomId: _requiredString(data, 'roomId'),

      roomTitle: _requiredString(data, 'roomTitle'),

      roomType: _requiredString(data, 'roomType'),

      roomLocation: _requiredString(data, 'roomLocation'),

      roomImageUrl: data['roomImageUrl']?.toString() ?? '',

      ownerId: _requiredString(data, 'ownerId'),

      ownerName: _requiredString(data, 'ownerName'),

      renterId: _requiredString(data, 'renterId'),

      renterName: _requiredString(data, 'renterName'),

      monthlyRent: monthlyRent.toDouble(),

      moveInDate: moveInDate.toUtc(),

      durationMonths: durationMonths,

      message: data['message']?.toString() ?? '',

      status: status,

      decisionReason: data['decisionReason']?.toString() ?? '',

      createdAt: _readDate(data['createdAt']),

      updatedAt: _readDate(data['updatedAt']),

      approvedAt: _readDate(data['approvedAt']),

      activatedAt: _readDate(data['activatedAt']),

      completedAt: _readDate(data['completedAt']),
    );
  }

  // ==========================================
  // FIRESTORE SERIALIZATION
  // ==========================================

  Map<String, dynamic> toMap() {
    return {
      'roomId': roomId,
      'roomTitle': roomTitle,
      'roomType': roomType,
      'roomLocation': roomLocation,
      'roomImageUrl': roomImageUrl,

      'ownerId': ownerId,
      'ownerName': ownerName,

      'renterId': renterId,
      'renterName': renterName,

      'monthlyRent': monthlyRent,

      'moveInDate': Timestamp.fromDate(moveInDate.toUtc()),

      'durationMonths': durationMonths,

      'message': message,

      'status': status.value,

      'decisionReason': decisionReason,

      'createdAt': _writeDate(createdAt),
      'updatedAt': _writeDate(updatedAt),
      'approvedAt': _writeDate(approvedAt),
      'activatedAt': _writeDate(activatedAt),
      'completedAt': _writeDate(completedAt),
    };
  }

  // ==========================================
  // DATE AND STRING HELPERS
  // ==========================================

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }

  static Timestamp? _writeDate(DateTime? value) {
    if (value == null) return null;

    return Timestamp.fromDate(value);
  }

  static String _requiredString(Map<String, dynamic> data, String key) {
    final value = data[key];

    if (value is! String || value.trim().isEmpty) {
      throw StateError('Invalid booking field: $key');
    }

    return value;
  }
}
