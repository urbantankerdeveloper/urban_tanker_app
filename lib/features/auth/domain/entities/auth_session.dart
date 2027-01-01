enum UserRole { customer, vendor, deliveryPartner, admin }

extension UserRolePresentation on UserRole {
  String get label => switch (this) {
    UserRole.customer => 'Customer',
    UserRole.vendor => 'Vendor',
    UserRole.deliveryPartner => 'Delivery partner',
    UserRole.admin => 'Admin',
  };

  String get routeSegment => switch (this) {
    UserRole.customer => 'customer',
    UserRole.vendor => 'vendor',
    UserRole.deliveryPartner => 'delivery-partner',
    UserRole.admin => 'admin',
  };
}

enum AdminRole { superAdmin, operations, finance }

extension AdminRolePresentation on AdminRole {
  String get label => switch (this) {
    AdminRole.superAdmin => 'Super admin',
    AdminRole.operations => 'Operations',
    AdminRole.finance => 'Finance',
  };
}

AdminRole? adminRoleFromBackend(Object? value) => switch (value) {
  'super_admin' => AdminRole.superAdmin,
  'operations' => AdminRole.operations,
  'finance' => AdminRole.finance,
  _ => null,
};

bool canAccessAdminRoute(AdminRole? role, String location) {
  if (location == '/admin/forbidden' || location == '/admin/home') return true;
  if (role == null) return false;
  if (location == '/admin/notifications') return true;
  if (location.startsWith('/admin/bookings') ||
      location.startsWith('/admin/partners') ||
      location.startsWith('/admin/live-map') ||
      location.startsWith('/admin/alerts')) {
    return role == AdminRole.superAdmin || role == AdminRole.operations;
  }
  if (location.startsWith('/admin/payments') ||
      location.startsWith('/admin/refunds')) {
    return role == AdminRole.superAdmin || role == AdminRole.finance;
  }
  if (location.startsWith('/admin/pricing') ||
      location.startsWith('/admin/coupons') ||
      location.startsWith('/admin/users') ||
      location.startsWith('/admin/reports') ||
      location.startsWith('/admin/audit')) {
    return role == AdminRole.superAdmin;
  }
  return location.startsWith('/admin/settings');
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
    this.adminRole,
    this.userId,
    this.name,
    this.email,
    this.phone,
    this.avatarUrl,
    this.roles = const [],
  });

  final UserRole role;
  final AuthMethod method;
  final AdminRole? adminRole;
  final String? userId;
  final String? name;
  final String? email;
  final String? phone;
  final String? avatarUrl;
  final List<UserRole> roles;

  AuthSession copyWith({
    UserRole? role,
    List<UserRole>? roles,
    String? name,
    String? email,
    String? phone,
    String? avatarUrl,
  }) => AuthSession(
    role: role ?? this.role,
    method: method,
    adminRole: adminRole,
    userId: userId,
    name: name ?? this.name,
    email: email ?? this.email,
    phone: phone ?? this.phone,
    avatarUrl: avatarUrl ?? this.avatarUrl,
    roles: roles ?? this.roles,
  );
}
