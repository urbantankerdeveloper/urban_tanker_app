import '../../features/auth/domain/entities/auth_session.dart';

String notificationDestinationFor(
  AuthSession session,
  Map<String, dynamic> data,
) {
  final bookingId = data['bookingId'] ?? data['booking_id'];
  if (session.role == UserRole.customer &&
      bookingId is String &&
      bookingId.isNotEmpty) {
    final reference = data['reference'] ?? data['booking_reference'];
    return Uri(
      path: '/customer/tracking',
      queryParameters: {
        'id': bookingId,
        if (reference is String && reference.isNotEmpty) 'reference': reference,
      },
    ).toString();
  }
  if (session.role == UserRole.deliveryPartner &&
      bookingId is String &&
      bookingId.isNotEmpty) {
    final eventType = data['eventType'] ?? data['event_type'];
    return switch (eventType) {
      'driver_order_offer' => '/driver/request/$bookingId',
      'driver_order_assigned' => '/driver/assigned/$bookingId',
      _ => '/driver/assigned/$bookingId',
    };
  }
  return '/home/${session.role.routeSegment}';
}
