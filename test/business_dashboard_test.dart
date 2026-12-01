import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/app/auth_feature_flags.dart';
import 'package:urban_tanker_app/app/providers.dart';
import 'package:urban_tanker_app/core/design_system/design_system.dart';
import 'package:urban_tanker_app/models/admin_dashboard_summary.dart';
import 'package:urban_tanker_app/screens/admin/admin_dashboard_screen.dart';

void main() {
  testWidgets('admin dashboard uses the shared business summary', (
    tester,
  ) async {
    final summary = AdminDashboardSummary(
      activeOrdersByStatus: {'pending_vendor': 2, 'en_route': 1},
      todayRevenuePaise: 125000,
      pendingPartnerApplications: 4,
      onlineVendors: 5,
      activeDrivers: 6,
      openOrderAlerts: 1,
      failedPayments: 2,
      stuckOrders: 0,
      generatedAt: DateTime(2026, 12, 1),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminDashboardSummaryProvider.overrideWith((ref) async => summary),
        ],
        child: MaterialApp(
          theme: buildNewUiLightTheme(),
          home: Scaffold(
            body: AdminDashboardScreen(
              userName: 'Asha',
              onOpenOperations: (_) {},
              onOpenReports: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    if (AuthFeatureFlags.richUi) {
      final summaryCard = find.byType(BusinessSummaryCard);
      expect(summaryCard, findsOneWidget);
      expect(
        find.descendant(of: summaryCard, matching: find.text('3')),
        findsOneWidget,
      );
    } else {
      expect(find.byType(BusinessSummaryCard), findsNothing);
    }
    await tester.drag(find.byType(ListView), const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(find.text('Payments & partners'), findsOneWidget);
    expect(find.text('Finance & partners'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
