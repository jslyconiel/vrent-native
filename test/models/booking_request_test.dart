import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/models/booking_request.dart';
import 'package:vrent/core/config/booking_config.dart';

BookingRequest createBooking({
  BookingStatus status = BookingStatus.pending,
  DateTime? moveInDate,
  int durationMonths = 6,
}) {
  return BookingRequest(
    id: 'test-booking-001',

    roomId: 'test-room-001',

    roomTitle: 'Emerald Residences',

    roomType: 'Private Room',

    roomLocation: 'Oroquieta City',

    ownerId: 'test-owner',

    ownerName: 'Test Owner',

    renterId: 'test-renter',

    renterName: 'Test Renter',

    monthlyRent: 3500,

    moveInDate: moveInDate ?? DateTime.utc(2027, 1, 1),

    durationMonths: durationMonths,

    status: status,
  );
}

void main() {
  group('Booking request model', () {
    test('Calculates estimated total rent', () {
      final booking = createBooking();

      expect(booking.estimatedTotalRent, 21000);
    });

    test('Pending booking does not reserve a slot', () {
      final booking = createBooking();

      expect(booking.reservesSlot, false);
    });

    test('Approved booking reserves a slot', () {
      final booking = createBooking(status: BookingStatus.approved);

      expect(booking.reservesSlot, true);
    });

    test('Active booking reserves a slot', () {
      final booking = createBooking(status: BookingStatus.active);

      expect(booking.reservesSlot, true);
    });

    test('Completed booking releases reservation state', () {
      final booking = createBooking(status: BookingStatus.completed);

      expect(booking.reservesSlot, false);
      expect(booking.isFinal, true);
    });

    test('Pending booking can be approved', () {
      final booking = createBooking();

      expect(booking.canTransitionTo(BookingStatus.approved), true);
    });

    test('Pending booking cannot become active directly', () {
      final booking = createBooking();

      expect(booking.canTransitionTo(BookingStatus.active), false);
    });

    test('Rejected booking cannot be approved', () {
      final booking = createBooking(status: BookingStatus.rejected);

      expect(booking.canTransitionTo(BookingStatus.approved), false);
    });

    test('Approved booking can become active', () {
      final booking = createBooking(status: BookingStatus.approved);

      expect(booking.canTransitionTo(BookingStatus.active), true);
    });

    test('Active tenancy can be completed', () {
      final booking = createBooking(status: BookingStatus.active);

      expect(booking.canTransitionTo(BookingStatus.completed), true);
    });

    test('Calculates rental end date', () {
      final booking = createBooking();

      expect(booking.estimatedEndDate, DateTime.utc(2027, 7, 1));
    });

    test('Handles shorter calendar months', () {
      final booking = createBooking(
        moveInDate: DateTime.utc(2027, 1, 31),
        durationMonths: 1,
      );

      expect(booking.estimatedEndDate, DateTime.utc(2027, 2, 28));
    });

    test('Converts booking to and from Firestore map', () {
      final original = createBooking();

      final restored = BookingRequest.fromMap(original.id, original.toMap());

      expect(restored.id, original.id);
      expect(restored.roomId, original.roomId);
      expect(restored.renterId, original.renterId);
      expect(restored.ownerId, original.ownerId);
      expect(restored.monthlyRent, original.monthlyRent);
      expect(restored.status, original.status);
      expect(restored.moveInDate, original.moveInDate);
    });

    test('Rejects invalid booking status', () {
      final booking = createBooking();

      final data = booking.toMap();

      data['status'] = 'unknown';

      expect(() => BookingRequest.fromMap(booking.id, data), throwsStateError);
    });
  });

  group('Booking configuration', () {
    test('Rejects duration below property minimum', () {
      expect(
        BookingConfig.isValidDuration(duration: 1, propertyMinimumStay: 3),
        false,
      );
    });

    test('Accepts valid rental duration', () {
      expect(
        BookingConfig.isValidDuration(duration: 6, propertyMinimumStay: 3),
        true,
      );
    });

    test('Rejects excessive rental duration', () {
      expect(
        BookingConfig.isValidDuration(duration: 121, propertyMinimumStay: 1),
        false,
      );
    });

    test('Rejects past move-in dates', () {
      final yesterday = BookingConfig.today.subtract(const Duration(days: 1));

      expect(BookingConfig.isValidMoveInDate(yesterday), false);
    });

    test('Accepts current move-in date', () {
      expect(BookingConfig.isValidMoveInDate(BookingConfig.today), true);
    });

    test('Rejects move-in dates beyond allowed period', () {
      final date = BookingConfig.latestMoveInDate.add(const Duration(days: 1));

      expect(BookingConfig.isValidMoveInDate(date), false);
    });

    test('Rejects short decision reasons', () {
      expect(BookingConfig.isValidDecisionReason('No'), false);
    });

    test('Accepts valid decision reasons', () {
      expect(
        BookingConfig.isValidDecisionReason(
          'The requested rental period is unavailable.',
        ),
        true,
      );
    });
  });
}
