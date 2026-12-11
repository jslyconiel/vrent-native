enum PaymentStatus {
  pending,
  submitted,
  verified,
  rejected,
  cancelled,
  unknown;

  static PaymentStatus fromValue(dynamic value) {
    return PaymentStatus.values.firstWhere(
      (item) => item.name == value,
      orElse: () => PaymentStatus.unknown,
    );
  }

  String get label {
    switch (this) {
      case PaymentStatus.pending:
        return 'Pending';
      case PaymentStatus.submitted:
        return 'Awaiting verification';
      case PaymentStatus.verified:
        return 'Verified';
      case PaymentStatus.rejected:
        return 'Rejected';
      case PaymentStatus.cancelled:
        return 'Cancelled';
      case PaymentStatus.unknown:
        return 'Unknown';
    }
  }
}

enum PaymentMethod {
  cash,
  gcash,
  maya,
  bankTransfer,
  unknown;

  static PaymentMethod fromValue(dynamic value) {
    return PaymentMethod.values.firstWhere(
      (item) => item.name == value,
      orElse: () => PaymentMethod.unknown,
    );
  }

  String get label {
    switch (this) {
      case PaymentMethod.cash:
        return 'Cash';
      case PaymentMethod.gcash:
        return 'GCash';
      case PaymentMethod.maya:
        return 'Maya';
      case PaymentMethod.bankTransfer:
        return 'Bank transfer';
      case PaymentMethod.unknown:
        return 'Unknown';
    }
  }
}

enum PaymentType {
  monthlyRent,
  securityDeposit,
  advanceRent,
  utilities,
  other,
  unknown;

  static PaymentType fromValue(dynamic value) {
    return PaymentType.values.firstWhere(
      (item) => item.name == value,
      orElse: () => PaymentType.unknown,
    );
  }

  String get label {
    switch (this) {
      case PaymentType.monthlyRent:
        return 'Monthly rent';
      case PaymentType.securityDeposit:
        return 'Security deposit';
      case PaymentType.advanceRent:
        return 'Advance rent';
      case PaymentType.utilities:
        return 'Utilities';
      case PaymentType.other:
        return 'Other payment';
      case PaymentType.unknown:
        return 'Unknown';
    }
  }
}
