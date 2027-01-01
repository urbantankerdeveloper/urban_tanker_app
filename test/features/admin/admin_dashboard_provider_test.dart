import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_bookings.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_dashboard.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_repository.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_dashboard_screen.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';

void main() {
  test('dashboard requests alerts for operations and super admin', () async {
    for (final role in const [AdminRole.operations, AdminRole.superAdmin]) {
      final repository = _FakeAdminRepository();
      final container = ProviderContainer(
        overrides: [
          adminRepositoryProvider.overrideWithValue(repository),
          authControllerProvider.overrideWith(() => _AuthController(role)),
        ],
      );
      addTearDown(container.dispose);

      final subscription = container.listen(adminDashboardProvider, (_, _) {});
      addTearDown(subscription.close);
      await container.read(adminDashboardProvider.future);

      expect(repository.includeAlerts, isTrue);
    }
  });

  test('dashboard omits alerts for finance', () async {
    final repository = _FakeAdminRepository();
    final container = ProviderContainer(
      overrides: [
        adminRepositoryProvider.overrideWithValue(repository),
        authControllerProvider.overrideWith(
          () => _AuthController(AdminRole.finance),
        ),
      ],
    );
    addTearDown(container.dispose);

    final subscription = container.listen(adminDashboardProvider, (_, _) {});
    addTearDown(subscription.close);
    await container.read(adminDashboardProvider.future);

    expect(repository.includeAlerts, isFalse);
  });

  testWidgets('dashboard renders without overflow at 360x640', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _AuthController(AdminRole.operations),
          ),
          adminDashboardProvider.overrideWith(
            (ref) async => const AdminDashboardData(
              summary: AdminDashboardSummary(
                todayBookings: 42,
                todayRevenuePaise: 6840000,
                onlineVehicles: 31,
                pendingPartnerApplications: 6,
                openOrderAlerts: 4,
                failedPayments: 2,
                stuckOrders: 1,
              ),
              actionItems: [],
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminDashboardScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Needs action'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _AuthController extends AuthController {
  _AuthController(this.adminRole);

  final AdminRole adminRole;

  @override
  Future<AuthSession?> build() async => AuthSession(
    role: UserRole.admin,
    method: AuthMethod.password,
    adminRole: adminRole,
  );
}

class _FakeAdminRepository implements AdminRepository {
  bool? includeAlerts;

  @override
  Future<AdminDashboardData> getDashboard({required bool includeAlerts}) async {
    this.includeAlerts = includeAlerts;
    return const AdminDashboardData(
      summary: AdminDashboardSummary(
        todayBookings: 42,
        todayRevenuePaise: 6840000,
        onlineVehicles: 31,
        pendingPartnerApplications: 6,
        openOrderAlerts: 4,
        failedPayments: 2,
        stuckOrders: 1,
      ),
      actionItems: [],
    );
  }

  @override
  Future<AdminFleetData> getFleet() async => const AdminFleetData(markers: []);

  @override
  Future<AdminBookingPage> getBookings({
    required int page,
    required String status,
    String? search,
  }) => throw UnsupportedError('Not used');

  @override
  Future<AdminBookingDetail> getBooking(String id) =>
      throw UnsupportedError('Not used');

  @override
  Future<List<AdminAssignmentOption>> getEligibleVehicles(String bookingId) =>
      throw UnsupportedError('Not used');

  @override
  Future<void> assignBooking({
    required String bookingId,
    required AdminAssignmentOption assignment,
    String? reason,
  }) => throw UnsupportedError('Not used');

  @override
  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime scheduledFor,
    required String reason,
  }) => throw UnsupportedError('Not used');

  @override
  Future<AdminDriverContact> getDriverContact(String bookingId) =>
      throw UnsupportedError('Not used');

  @override
  Future<void> cancelBooking({
    required String bookingId,
    required String reason,
  }) => throw UnsupportedError('Not used');

  @override
  Future<void> refundPayment({
    required String paymentId,
    required double amountRupees,
  }) => throw UnsupportedError('Not used');
}
