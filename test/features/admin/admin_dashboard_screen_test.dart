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
  testWidgets('shows live summary and action queue at 360x640', (tester) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(
            _TestAdminRepository(
              AdminDashboardData(
                summary: _summary,
                actionItems: const [
                  AdminActionItem(
                    id: 'alert-1',
                    title: 'Unassigned order',
                    detail: 'UT-1001 requires dispatcher attention',
                    bookingId: 'booking-1',
                    reference: 'UT-1001',
                    updatedAt: null,
                  ),
                ],
              ),
            ),
          ),
          authControllerProvider.overrideWith(_TestAuthController.new),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminDashboardScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('Needs action'), findsOneWidget);
    expect(find.text('UT-1001 · Unassigned order'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows an empty action state when there is no work', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(
            _TestAdminRepository(
              const AdminDashboardData(summary: _summary, actionItems: []),
            ),
          ),
          authControllerProvider.overrideWith(_TestAuthController.new),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminDashboardScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nothing needs attention'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

const _summary = AdminDashboardSummary(
  todayBookings: 42,
  todayRevenuePaise: 6840000,
  onlineVehicles: 31,
  pendingPartnerApplications: 6,
  openOrderAlerts: 2,
  failedPayments: 1,
  stuckOrders: 0,
);

class _TestAdminRepository implements AdminRepository {
  const _TestAdminRepository(this.dashboard);

  final AdminDashboardData dashboard;

  @override
  Future<AdminDashboardData> getDashboard({required bool includeAlerts}) async {
    return dashboard;
  }

  @override
  Future<AdminFleetData> getFleet() async => const AdminFleetData(markers: []);

  @override
  Future<AdminBookingPage> getBookings({
    required int page,
    required String status,
    String? search,
  }) => throw UnimplementedError();

  @override
  Future<AdminBookingDetail> getBooking(String id) =>
      throw UnimplementedError();

  @override
  Future<List<AdminAssignmentOption>> getEligibleVehicles(String bookingId) =>
      throw UnimplementedError();

  @override
  Future<void> assignBooking({
    required String bookingId,
    required AdminAssignmentOption assignment,
    String? reason,
  }) => throw UnimplementedError();

  @override
  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime scheduledFor,
    required String reason,
  }) => throw UnimplementedError();

  @override
  Future<AdminDriverContact> getDriverContact(String bookingId) =>
      throw UnimplementedError();

  @override
  Future<void> cancelBooking({
    required String bookingId,
    required String reason,
  }) => throw UnimplementedError();

  @override
  Future<void> refundPayment({
    required String paymentId,
    required double amountRupees,
  }) => throw UnimplementedError();
}

class _TestAuthController extends AuthController {
  @override
  Future<AuthSession?> build() async => const AuthSession(
    role: UserRole.admin,
    adminRole: AdminRole.superAdmin,
    method: AuthMethod.password,
  );
}
