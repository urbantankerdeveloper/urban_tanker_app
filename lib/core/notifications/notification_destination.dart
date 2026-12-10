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
  return '/home/${session.role.routeSegment}';
}
