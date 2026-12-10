enum UserRole { customer, vendor, deliveryPartner }

extension UserRolePresentation on UserRole {
  String get label => switch (this) {
    UserRole.customer => 'Customer',
    UserRole.vendor => 'Vendor',
    UserRole.deliveryPartner => 'Delivery partner',
  };

  String get routeSegment => switch (this) {
    UserRole.customer => 'customer',
    UserRole.vendor => 'vendor',
    UserRole.deliveryPartner => 'delivery-partner',
  };
}

UserRole? userRoleFromRouteSegment(String? segment) {
  for (final role in UserRole.values) {
    if (role.routeSegment == segment) {
      return role;
    }
  }
  return null;
}

enum AuthMethod { password, mobileOtp }

class AuthSession {
  const AuthSession({
    required this.role,
    required this.method,
    this.userId,
    this.name,
    this.email,
  });

  final UserRole role;
  final AuthMethod method;
  final String? userId;
  final String? name;
  final String? email;
}
