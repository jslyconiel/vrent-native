enum NotificationType {
  bookingRequested,
  bookingApproved,
  bookingRejected,
  bookingCancelled,
  bookingActivated,
  bookingCompleted,
  newMessage,
  paymentReminder,
  paymentReceived,
  receiptAvailable,
  propertyVerified,
  propertyRestricted,
  accountUpdate,
  ownerAnnouncement,
  systemAnnouncement,
  unknown;

  static NotificationType fromValue(dynamic value) {
    for (final type in NotificationType.values) {
      if (type.name == value) {
        return type;
      }
    }

    return NotificationType.unknown;
  }

  String get label {
    switch (this) {
      case bookingRequested:
        return 'Booking request';
      case bookingApproved:
        return 'Booking approved';
      case bookingRejected:
        return 'Booking rejected';
      case bookingCancelled:
        return 'Booking cancelled';
      case bookingActivated:
        return 'Tenancy activated';
      case bookingCompleted:
        return 'Tenancy completed';
      case newMessage:
        return 'New message';
      case paymentReminder:
        return 'Payment reminder';
      case paymentReceived:
        return 'Payment received';
      case receiptAvailable:
        return 'Receipt available';
      case propertyVerified:
        return 'Property verified';
      case propertyRestricted:
        return 'Property restricted';
      case accountUpdate:
        return 'Account update';
      case ownerAnnouncement:
        return 'Owner announcement';
      case systemAnnouncement:
        return 'System announcement';
      case unknown:
        return 'Notification';
    }
  }

  bool get isBooking =>
      this == bookingRequested ||
      this == bookingApproved ||
      this == bookingRejected ||
      this == bookingCancelled ||
      this == bookingActivated ||
      this == bookingCompleted;

  bool get isPayment =>
      this == paymentReminder ||
      this == paymentReceived ||
      this == receiptAvailable;

  bool get isAnnouncement =>
      this == ownerAnnouncement || this == systemAnnouncement;
}
