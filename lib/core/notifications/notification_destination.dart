import '../../features/auth/domain/entities/auth_session.dart';

String notificationDestinationFor(
  AuthSession session,
  Map<String, dynamic> data,
) {
  final bookingId = data['bookingId'];
  if (session.role == UserRole.customer &&
      bookingId is String &&
      bookingId.isNotEmpty) {
    final reference = data['reference'];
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
    return switch (data['eventType']) {
      'driver_order_offer' => '/driver/request/$bookingId',
      'driver_order_assigned' => '/driver/assigned/$bookingId',
      _ => '/driver/assigned/$bookingId',
    };
  }
  return '/home/${session.role.routeSegment}';
}
