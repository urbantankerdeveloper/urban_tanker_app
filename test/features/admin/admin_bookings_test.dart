import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_bookings.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_bookings_screen.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';

void main() {
  test('booking page parses list and paging metadata', () {
    final page = AdminBookingPage.fromJson({
      'rows': [
        {
          'id': 'booking-1',
          'reference': 'UT-20431',
          'status': 'pending_vendor',
          'service_code': 'water',
          'capacity_litres': 12000,
          'address_text': 'Whitefield',
          'scheduled_for': '2027-01-01T16:00:00Z',
          'quoted_amount_paise': 182900,
          'profiles': {'full_name': 'Ravi'},
        },
      ],
      'page': 1,
      'pageSize': 25,
      'total': 1,
    });

    expect(page.rows, hasLength(1));
    expect(page.rows.first.reference, 'UT-20431');
    expect(page.rows.first.customerName, 'Ravi');
    expect(page.rows.first.amountPaise, 182900);
  });

  test('booking detail masks customer mobile and parses payment', () {
    final detail = AdminBookingDetail.fromJson({
      'id': 'booking-1',
      'reference': 'UT-20431',
      'status': 'vendor_assigned',
      'service_code': 'water',
      'capacity_litres': 12000,
      'address_text': 'Whitefield',
      'quoted_amount_paise': 182900,
      'profiles': {'full_name': 'Ravi'},
      'customer_phone_masked': '+91 98•••••210',
      'payment': {
        'id': 'payment-1',
        'amount_paise': 182900,
        'refunded_paise': 0,
        'status': 'paid',
        'method': 'upi',
        'currency': 'INR',
      },
      'events': [],
      'notifications': [],
    });

    expect(detail.customerPhoneMasked, '+91 98•••••210');
    expect(detail.payment?.remainingRefundPaise, 182900);
  });

  testWidgets('booking list renders empty state without overflow at 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminBookingsProvider.overrideWith(
            (ref, query) async => const AdminBookingPage(
              rows: [],
              page: 1,
              pageSize: 25,
              total: 0,
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminBookingsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No bookings found'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
