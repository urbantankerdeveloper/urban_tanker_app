import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/core/notifications/notification_destination.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';

void main() {
  group('notificationDestinationFor', () {
    test('opens customer booking tracking when payload includes a booking', () {
      const session = AuthSession(
        role: UserRole.customer,
        method: AuthMethod.password,
        userId: 'customer-1',
      );

      expect(
        notificationDestinationFor(session, {
          'bookingId': 'booking-1',
          'reference': 'UT 100',
        }),
        '/customer/tracking?id=booking-1&reference=UT+100',
      );
    });

    test('opens the role home if the notification has no booking', () {
      const session = AuthSession(
        role: UserRole.deliveryPartner,
        method: AuthMethod.mobileOtp,
        userId: 'driver-1',
      );

      expect(
        notificationDestinationFor(session, {'eventType': 'trip.updated'}),
        '/home/delivery-partner',
      );
    });

    test('opens a new driver offer from its push notification', () {
      const session = AuthSession(
        role: UserRole.deliveryPartner,
        method: AuthMethod.mobileOtp,
        userId: 'driver-1',
      );

      expect(
        notificationDestinationFor(session, {
          'eventType': 'driver_order_offer',
          'bookingId': 'booking-1',
        }),
        '/driver/request/booking-1',
      );
    });

    test(
      'opens the assigned-order view for driver assignment notifications',
      () {
        const session = AuthSession(
          role: UserRole.deliveryPartner,
          method: AuthMethod.mobileOtp,
          userId: 'driver-1',
        );

        expect(
          notificationDestinationFor(session, {
            'eventType': 'driver_order_assigned',
            'bookingId': 'booking-1',
          }),
          '/driver/assigned/booking-1',
        );
      },
    );

    test('supports backend snake_case notification payload keys', () {
      const session = AuthSession(
        role: UserRole.deliveryPartner,
        method: AuthMethod.mobileOtp,
        userId: 'driver-1',
      );

      expect(
        notificationDestinationFor(session, {
          'event_type': 'driver_order_offer',
          'booking_id': 'booking-1',
        }),
        '/driver/request/booking-1',
      );
    });
  });
}
