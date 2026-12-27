import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_bookings.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_dashboard.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_repository.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_booking_detail_screen.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';

void main() {
  testWidgets(
    'shows safe booking details and role-limited actions at 360x640',
    (tester) async {
      tester.view
        ..physicalSize = const Size(360, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            adminRepositoryProvider.overrideWithValue(
              _BookingRepository(_detail),
            ),
            authControllerProvider.overrideWith(_OperationsAuthController.new),
          ],
          child: const MaterialApp(
            home: AdminBookingDetailScreen(bookingId: 'booking-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('UT-1001'), findsOneWidget);
      expect(find.text('+91 98•••••210'), findsOneWidget);
      expect(find.text('9876543210'), findsNothing);
      expect(find.text('Assign partner and vehicle'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Cancel booking'),
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Cancel booking'), findsOneWidget);
      expect(find.textContaining('Issue refund'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}

final _detail = AdminBookingDetail(
  summary: AdminBookingSummary(
    id: 'booking-1',
    reference: 'UT-1001',
    status: 'pending_vendor',
    serviceCode: 'water',
    capacityLitres: 12000,
    address: 'Bengaluru',
    scheduledFor: DateTime.utc(2035, 1, 1),
    amountPaise: 100000,
    customerName: 'Jordan Smith',
    vendorName: null,
    createdAt: DateTime.utc(2034, 12, 1),
  ),
  customerPhoneMasked: '+91 98•••••210',
  payment: const AdminBookingPayment(
    id: 'payment-1',
    amountPaise: 100000,
    refundedPaise: 0,
    status: 'paid',
    method: 'card',
    currency: 'INR',
  ),
  driverName: null,
  vehicleRegistration: null,
  events: const [],
  notifications: const [],
  vendorId: null,
  vehicleId: null,
  driverId: null,
);

class _BookingRepository implements AdminRepository {
  const _BookingRepository(this.detail);

  final AdminBookingDetail detail;

  @override
  Future<AdminBookingDetail> getBooking(String id) async => detail;

  @override
  Future<AdminBookingPage> getBookings({
    required int page,
    required String status,
    String? search,
  }) => throw UnimplementedError();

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
  Future<void> cancelBooking({
    required String bookingId,
    required String reason,
  }) => throw UnimplementedError();

  @override
  Future<AdminDriverContact> getDriverContact(String bookingId) =>
      throw UnimplementedError();

  @override
  Future<AdminDashboardData> getDashboard({required bool includeAlerts}) =>
      throw UnimplementedError();

  @override
  Future<AdminFleetData> getFleet() => throw UnimplementedError();

  @override
  Future<void> refundPayment({
    required String paymentId,
    required double amountRupees,
  }) => throw UnimplementedError();

  @override
  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime scheduledFor,
    required String reason,
  }) => throw UnimplementedError();
}

class _OperationsAuthController extends AuthController {
  @override
  Future<AuthSession?> build() async => const AuthSession(
    role: UserRole.admin,
    adminRole: AdminRole.operations,
    method: AuthMethod.password,
  );
}
