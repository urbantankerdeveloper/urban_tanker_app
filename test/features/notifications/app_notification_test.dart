import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/notifications/domain/app_notification.dart';

void main() {
  test('parses notification payload and uses message as its preview', () {
    final notification = AppNotification.fromJson({
      'id': 'notification-1',
      'event_type': 'driver_order_offer',
      'title': 'New delivery request',
      'payload': {'message': 'Booking UT-100 is available.'},
      'created_at': '2027-01-01T10:00:00Z',
      'read_at': null,
    });

    expect(notification.isRead, isFalse);
    expect(notification.detail, 'Booking UT-100 is available.');
    expect(notification.createdAt, isNotNull);
  });

  test('rejects notification rows without their required identity', () {
    expect(
      () => AppNotification.fromJson({
        'event_type': 'driver_order_offer',
        'title': 'New delivery request',
      }),
      throwsFormatException,
    );
  });
}
