import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:urban_tanker_app/core/widgets/primary_button.dart';
import 'package:urban_tanker_app/core/theme/app_shad_theme.dart';
import 'package:urban_tanker_app/features/partner/driver/domain/driver_dashboard.dart';
import 'package:urban_tanker_app/features/partner/driver/domain/driver_repository.dart';
import 'package:urban_tanker_app/features/partner/driver/presentation/driver_dashboard_screen.dart';
import 'package:urban_tanker_app/features/partner/driver/presentation/driver_order_screens.dart';
import 'package:urban_tanker_app/features/partner/driver/presentation/driver_repository_provider.dart';

void main() {
  testWidgets('driver home shows API-backed request data without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _TestDriverRepository();
    final router = _testRouter();
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driverDashboardProvider.overrideWith((ref) async => _dashboard()),
          driverRepositoryProvider.overrideWithValue(repository),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp.router(
            builder: (context, child) => ShadAppBuilder(child: child!),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('NEW REQUEST'), 300);
    expect(find.text('Ravi Kumar'), findsOneWidget);
    expect(find.text('NEW REQUEST'), findsOneWidget);
    expect(find.text('Water tanker'), findsOneWidget);
    expect(find.text('₹1,450'), findsOneWidget);
    expect(find.text('Insurance expires in 12 days'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('driver can open a request and accept it', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _TestDriverRepository();
    final router = _testRouter(initialLocation: '/driver/request/order-1');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driverDashboardProvider.overrideWith((ref) async => _dashboard()),
          driverRepositoryProvider.overrideWithValue(repository),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp.router(
            builder: (context, child) => ShadAppBuilder(child: child!),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      router.routeInformationProvider.value.uri.path,
      '/driver/request/order-1',
    );
    expect(find.text('NEW REQUEST'), findsOneWidget);
    expect(find.text('₹1,450'), findsOneWidget);
    expect(find.text('Plot 14, Whitefield'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Accept order'), 200);
    await tester.ensureVisible(find.text('Accept order'));
    await tester.tap(find.text('Accept order'));
    await tester.pumpAndSettle();

    expect(repository.acceptedOrderId, 'order-1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('driver orders separate requests, active trips, and history', (
    tester,
  ) async {
    final base = _dashboard();
    final dashboard = DriverDashboard(
      driver: base.driver,
      orders: [
        _order(
          id: 'request-1',
          reference: 'UT-REQUEST',
          status: 'vendor_assigned',
          isAvailable: true,
        ),
        _order(id: 'active-1', reference: 'UT-ACTIVE', status: 'en_route'),
        _order(id: 'history-1', reference: 'UT-HISTORY', status: 'delivered'),
      ],
    );
    final router = _testRouter(initialLocation: '/driver/orders');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driverDashboardProvider.overrideWith((ref) async => dashboard),
          driverRepositoryProvider.overrideWithValue(_TestDriverRepository()),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp.router(
            builder: (context, child) => ShadAppBuilder(child: child!),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Requests (1)'), findsOneWidget);
    expect(find.textContaining('UT-REQUEST'), findsOneWidget);
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(find.byType(DriverRequestScreen), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('UT-ACTIVE'), findsOneWidget);

    await tester.tap(find.text('History (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('UT-HISTORY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trip controls display the next server-backed status action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _TestDriverRepository();
    final router = _testRouter(initialLocation: '/driver/trip/order-1');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driverDashboardProvider.overrideWith((ref) async => _dashboard()),
          driverRepositoryProvider.overrideWithValue(repository),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp.router(
            builder: (context, child) => ShadAppBuilder(child: child!),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(DriverTripControlsScreen), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Slide to start trip'), 200);
    expect(find.text('Slide to start trip'), findsOneWidget);
    expect(find.text('Route map unavailable'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reject requires a selected reason', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _TestDriverRepository();
    final router = _testRouter(initialLocation: '/driver/request/order-1');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driverDashboardProvider.overrideWith((ref) async => _dashboard()),
          driverRepositoryProvider.overrideWithValue(repository),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp.router(
            builder: (context, child) => ShadAppBuilder(child: child!),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Reject request'), 200);
    await tester.tap(find.text('Reject request'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Confirm rejection'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    final confirm = tester.widget<PrimaryButton>(
      find.widgetWithText(PrimaryButton, 'Confirm rejection'),
    );
    expect(confirm.onPressed, isNull);
    await tester.tap(find.text('Pickup too far from me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm rejection'));
    await tester.pumpAndSettle();

    expect(repository.rejectedReason, 'Pickup too far from me');
    expect(tester.takeException(), isNull);
  });

  testWidgets('driver verification submits a 4-digit OTP after arrival', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = _TestDriverRepository();
    final router = _testRouter(initialLocation: '/driver/assigned/order-1');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driverDashboardProvider.overrideWith(
            (ref) async => _dashboard(status: 'arrived'),
          ),
          driverRepositoryProvider.overrideWithValue(repository),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp.router(
            builder: (context, child) => ShadAppBuilder(child: child!),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    for (var index = 0; index < 4; index++) {
      await tester.ensureVisible(fields.at(index));
      await tester.enterText(fields.at(index), '$index');
    }
    await tester.ensureVisible(find.text('Verify and complete delivery'));
    await tester.tap(find.text('Verify and complete delivery'));
    await tester.pumpAndSettle();

    expect(repository.verifiedOtp, '0123');
    expect(tester.takeException(), isNull);
  });

  testWidgets('driver can report an access issue with required details', (
    tester,
  ) async {
    final repository = _TestDriverRepository();
    final router = _testRouter(initialLocation: '/driver/access-issue/order-1');
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          driverDashboardProvider.overrideWith((ref) async => _dashboard()),
          driverRepositoryProvider.overrideWithValue(repository),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp.router(
            builder: (context, child) => ShadAppBuilder(child: child!),
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Issue type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gate or building access issue').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      'The customer gate is locked.',
    );
    await tester.tap(find.text('Send report'));
    await tester.pumpAndSettle();

    expect(repository.reportedIssueCategory, 'gate_access');
    expect(repository.reportedIssueDetails, 'The customer gate is locked.');
    expect(find.text('Issue reported'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

DriverDashboard _dashboard({String status = 'vendor_assigned'}) {
  return DriverDashboard(
    driver: const DriverProfile(
      id: 'driver-1',
      name: 'Ravi Kumar',
      isActive: true,
      isOnline: true,
      verification: 'approved',
    ),
    orders: [
      DriverOrder(
        id: 'order-1',
        reference: 'UT-20417',
        service: 'Water tanker',
        location: 'Plot 14, Whitefield',
        status: status,
        amountPaise: 145000,
        isAvailable: status == 'vendor_assigned',
        offerId: 'offer-1',
        offerExpiresAt: DateTime.now().add(const Duration(minutes: 1)),
      ),
    ],
  );
}

class _TestDriverRepository implements DriverRepository {
  String? acceptedOrderId;
  String? rejectedReason;
  String? verifiedOtp;
  String? reportedIssueCategory;
  String? reportedIssueDetails;

  @override
  Future<DriverDashboard> getDashboard() async => _dashboard();

  @override
  Future<void> setAvailability(bool isOnline) async {}

  @override
  Future<void> acceptOrder({
    required String orderId,
    required String offerId,
  }) async {
    acceptedOrderId = orderId;
  }

  @override
  Future<void> rejectOrder({
    required String orderId,
    required String reason,
  }) async {
    rejectedReason = reason;
  }

  @override
  Future<void> reportIssue({
    required String orderId,
    required String category,
    required String details,
  }) async {
    reportedIssueCategory = category;
    reportedIssueDetails = details;
  }

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  }) async {}

  @override
  Future<void> verifyDelivery({
    required String orderId,
    required String otp,
  }) async {
    verifiedOtp = otp;
  }

  @override
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
    String? bookingId,
  }) async {}
}

GoRouter _testRouter({String initialLocation = '/'}) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const DriverDashboardScreen(),
    ),
    GoRoute(
      path: '/driver/orders',
      builder: (context, state) => const DriverOrdersScreen(),
    ),
    GoRoute(
      path: '/driver/request/:id',
      builder: (context, state) =>
          DriverRequestScreen(orderId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/driver/assigned/:id',
      builder: (context, state) =>
          DriverAssignedOrderScreen(orderId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/driver/trip/:id',
      builder: (context, state) =>
          DriverTripControlsScreen(orderId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/driver/access-issue/:id',
      builder: (context, state) =>
          DriverAccessIssueScreen(orderId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/home/delivery-partner',
      builder: (context, state) => const DriverDashboardScreen(),
    ),
  ],
);

DriverOrder _order({
  required String id,
  required String reference,
  required String status,
  bool isAvailable = false,
}) => DriverOrder(
  id: id,
  reference: reference,
  service: 'Water tanker',
  location: 'Plot 14, Whitefield',
  status: status,
  amountPaise: 145000,
  isAvailable: isAvailable,
  offerId: isAvailable ? 'offer-$id' : null,
  offerExpiresAt: isAvailable
      ? DateTime.now().add(const Duration(minutes: 1))
      : null,
);
