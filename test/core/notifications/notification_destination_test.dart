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
  });
}
