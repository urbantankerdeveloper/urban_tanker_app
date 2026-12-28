import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';

void main() {
  group('admin route permissions', () {
    test('Operations can open bookings and partners only', () {
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/bookings'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/partners'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/alerts'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/payments'),
        isFalse,
      );
      expect(
        canAccessAdminRoute(AdminRole.operations, '/admin/refunds'),
        isFalse,
      );
    });

    test('Finance cannot open operations areas', () {
      expect(
        canAccessAdminRoute(AdminRole.finance, '/admin/bookings'),
        isFalse,
      );
      expect(
        canAccessAdminRoute(AdminRole.finance, '/admin/partners'),
        isFalse,
      );
      expect(canAccessAdminRoute(AdminRole.finance, '/admin/settings'), isTrue);
      expect(canAccessAdminRoute(AdminRole.finance, '/admin/payments'), isTrue);
      expect(canAccessAdminRoute(AdminRole.finance, '/admin/refunds'), isTrue);
      expect(canAccessAdminRoute(AdminRole.finance, '/admin/pricing'), isFalse);
      expect(canAccessAdminRoute(AdminRole.finance, '/admin/coupons'), isFalse);
    });

    test('Super admin can open every admin area', () {
      expect(
        canAccessAdminRoute(AdminRole.superAdmin, '/admin/bookings'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.superAdmin, '/admin/partners'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.superAdmin, '/admin/settings'),
        isTrue,
      );
      expect(
        canAccessAdminRoute(AdminRole.superAdmin, '/admin/payments'),
        isTrue,
      );
      expect(canAccessAdminRoute(AdminRole.superAdmin, '/admin/audit'), isTrue);
    });

    test('an admin without an access role is limited to the dashboard', () {
      expect(canAccessAdminRoute(null, '/admin/home'), isTrue);
      expect(canAccessAdminRoute(null, '/admin/forbidden'), isTrue);
      expect(canAccessAdminRoute(null, '/admin/bookings'), isFalse);
      expect(canAccessAdminRoute(null, '/admin/settings'), isFalse);
      expect(canAccessAdminRoute(null, '/admin/users'), isFalse);
    });
  });
}
