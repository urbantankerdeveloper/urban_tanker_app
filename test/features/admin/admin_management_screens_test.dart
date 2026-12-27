import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_management.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_coupons_screen.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_pricing_screen.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';

void main() {
  testWidgets('coupon management handles the empty state on a small screen', (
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
          adminManagementRepositoryProvider.overrideWithValue(
            _TestManagementRepository(
              coupons: const AdminRecordPage(
                rows: [],
                page: 1,
                pageSize: 25,
                total: 0,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminCouponsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Coupons'), findsOneWidget);
    expect(find.text('No coupons yet'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('service pricing renders service and capacity prices', (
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
          adminManagementRepositoryProvider.overrideWithValue(
            _TestManagementRepository(
              services: const AdminRecordPage(
                rows: [
                  {
                    'id': 'service-1',
                    'name': 'Water tanker',
                    'code': 'water_tanker',
                    'description': 'Potable water delivery',
                    'is_active': true,
                    'base_price_paise': 250000,
                    'config': {
                      'capacityOptions': ['5000 litres'],
                      'optionSurchargesPaise': {
                        'capacity': {'5000 litres': 15000},
                      },
                    },
                  },
                ],
                page: 1,
                pageSize: 50,
                total: 1,
              ),
            ),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: AdminPricingScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Water tanker'), findsOneWidget);
    expect(find.text('Base price  ₹2500.00'), findsOneWidget);
    expect(find.text('5000 litres  ·  +₹150.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _TestManagementRepository implements AdminManagementRepository {
  _TestManagementRepository({this.coupons, this.services});

  final AdminRecordPage? coupons;
  final AdminRecordPage? services;

  @override
  Future<AdminRecordPage> getCoupons({required int page}) async =>
      coupons ??
      const AdminRecordPage(rows: [], page: 1, pageSize: 25, total: 0);

  @override
  Future<AdminRecordPage> getServices({required int page}) async =>
      services ??
      const AdminRecordPage(rows: [], page: 1, pageSize: 50, total: 0);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
