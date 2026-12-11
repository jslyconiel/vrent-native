class BookingConfig {
  BookingConfig._();

  // Firestore collection.
  static const String collectionName = 'booking_requests';

  // Rental duration.
  static const int minimumDurationMonths = 1;

  static const int maximumDurationMonths = 120;

  // Application message.
  static const int maximumMessageLength = 1000;

  // Owner rejection reason.
  static const int minimumReasonLength = 5;

  static const int maximumReasonLength = 500;

  // Maximum advance application period.
  static const int maximumAdvanceBookingDays = 365;

  // One application reserves one property slot.
  static const int slotsPerBooking = 1;

  // Currency.
  static const String currencyCode = 'PHP';

  static const String currencySymbol = '₱';

  // Booking list page size.
  static const int pageSize = 30;

  // Normalize a selected calendar date.
  static DateTime normalizeDate(DateTime date) {
    return DateTime.utc(date.year, date.month, date.day);
  }

  // Current Philippine calendar date.
  static DateTime get today {
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));

    return normalizeDate(now);
  }

  static DateTime get latestMoveInDate {
    return today.add(const Duration(days: maximumAdvanceBookingDays));
  }

  // Validate the rental duration.
  static bool isValidDuration({
    required int duration,
    required int propertyMinimumStay,
  }) {
    if (propertyMinimumStay < minimumDurationMonths ||
        propertyMinimumStay > maximumDurationMonths) {
      return false;
    }

    return duration >= propertyMinimumStay && duration <= maximumDurationMonths;
  }

  // Validate the selected move-in date.
  static bool isValidMoveInDate(DateTime date) {
    final selected = normalizeDate(date);

    return !selected.isBefore(today) && !selected.isAfter(latestMoveInDate);
  }

  // Validate the application message.
  static bool isValidMessage(String message) {
    return message.trim().length <= maximumMessageLength;
  }

  // Validate the rejection reason.
  static bool isValidDecisionReason(String reason) {
    final length = reason.trim().length;

    return length >= minimumReasonLength && length <= maximumReasonLength;
  }
}
