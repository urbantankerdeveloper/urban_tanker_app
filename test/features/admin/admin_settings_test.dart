import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:urban_tanker_app/core/theme/app_shad_theme.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_management.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_settings_screen.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';

void main() {
  testWidgets('settings renders role tools without overflow at 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AdminAuthController(AdminRole.superAdmin),
          ),
          adminDispatchSettingsProvider.overrideWith(
            (ref) async => const <String, Object?>{
              'manualAssignmentModeEnabled': false,
            },
          ),
          adminNotificationSettingsProvider.overrideWith(
            (ref) async => const <String, Object?>{
              'unassignedAlertMinutes': 15,
              'emailRecipients': <String>['ops@example.com'],
              'whatsappRecipients': <String>['+919876543210'],
            },
          ),
        ],
        child: ShadTheme(
          data: AppShadTheme.admin,
          child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Payments and refunds'), findsOneWidget);
    expect(find.text('Tanker pricing'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Biometric unlock'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Biometric unlock'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Log out'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Log out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('super admin sees all settings rows', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AdminAuthController(AdminRole.superAdmin),
          ),
          adminNotificationSettingsProvider.overrideWith(
            (ref) async => const <String, Object?>{
              'unassignedAlertMinutes': 15,
              'emailRecipients': <String>['ops@example.com'],
              'whatsappRecipients': <String>['+919876543210'],
            },
          ),
          adminCouponsProvider.overrideWith(
            (ref, query) async => const AdminRecordPage(
              rows: [
                <String, Object?>{'id': 'coupon-1', 'is_active': true},
              ],
              page: 1,
              pageSize: 25,
              total: 1,
            ),
          ),
        ],
        child: ShadTheme(
          data: AppShadTheme.admin,
          child: const MaterialApp(home: Scaffold(body: AdminSettingsScreen())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final title in const [
      'Tanker pricing',
      'Fees, tax and surcharge',
      'Coupons',
      'Time slots and areas',
      'Unassigned alert after',
      'Payments and refunds',
      'Reports and audit log',
      'Email alerts',
      'WhatsApp alerts',
      'Recipients',
      'Alert log',
      'Admin users and roles',
      'Biometric unlock',
      'Dark mode',
    ]) {
      await tester.scrollUntilVisible(
        find.text(title),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(title), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}

class _AdminAuthController extends AuthController {
  _AdminAuthController(this.adminRole);

  final AdminRole adminRole;

  @override
  Future<AuthSession?> build() async => AuthSession(
    role: UserRole.admin,
    method: AuthMethod.password,
    adminRole: adminRole,
  );
}
