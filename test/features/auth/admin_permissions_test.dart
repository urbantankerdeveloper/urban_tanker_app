import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';

void main() {
  group('admin route permissions', () {
    test('operations can access booking and partner areas only', () {
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/bookings'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/partners'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/payments'),
        isFalse,
      );
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/users'),
        isFalse,
      );
    });

    test('finance can access payments and refunds only', () {
      expect(canAccessAdminRoute(AdminRole.finance, '/admin/payments'), isTrue);
      expect(
        canAccessAdminRoute(AdminRole.finance, '/admin/bookings'),
        isFalse,
      );
      expect(canAccessAdminRoute(AdminRole.finance, '/admin/pricing'), isFalse);
    });

    test('super admin can access every admin area', () {
      expect(
        canAccessAdminRoute(AdminRole.superAdmin, '/admin/bookings'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.superAdmin, '/admin/payments'),
        isTrue,
      );
      expect(canAccessAdminRoute(AdminRole.superAdmin, '/admin/users'), isTrue);
    });

    test('accounts without an admin role cannot enter protected areas', () {
      expect(canAccessAdminRoute(null, '/admin/bookings'), isFalse);
      expect(canAccessAdminRoute(null, '/admin/settings'), isFalse);
    });
  });
}
