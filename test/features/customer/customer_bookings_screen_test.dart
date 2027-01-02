import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/customer/booking/domain/customer_order.dart';
import 'package:urban_tanker_app/features/customer/booking/presentation/customer_repository_provider.dart';
import 'package:urban_tanker_app/features/customer/bookings/presentation/customer_bookings_screen.dart';

void main() {
  testWidgets('every booking can be tracked, including unassigned bookings', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/customer/bookings',
      routes: [
        GoRoute(
          path: '/customer/bookings',
          builder: (_, _) => const CustomerBookingsScreen(),
        ),
        GoRoute(
          path: '/customer/tracking',
          builder: (_, state) => Scaffold(
            body: Text(
              'Tracking ${state.uri.queryParameters['id']} '
              '${state.uri.queryParameters['reference']}',
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerOrdersProvider.overrideWith(
            (ref) async => const [
              CustomerOrder(
                id: 'pending-booking',
                reference: 'UT-PENDING',
                service: 'Water tanker',
                location: 'Test location',
                amountPaise: 100000,
                status: 'pending_vendor',
              ),
              CustomerOrder(
                id: 'completed-booking',
                reference: 'UT-COMPLETED',
                service: 'Borewell',
                location: 'Another location',
                amountPaise: 200000,
                status: 'delivered',
              ),
            ],
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Track Booking'), findsNWidgets(2));

    await tester.tap(find.text('Track Booking').first);
    await tester.pumpAndSettle();

    expect(
      find.text('Tracking pending-booking UT-PENDING'),
      findsOneWidget,
    );
  });
}
