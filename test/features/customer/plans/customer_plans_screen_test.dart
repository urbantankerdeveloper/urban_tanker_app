import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/customer/booking/domain/customer_order.dart';
import 'package:urban_tanker_app/features/customer/booking/presentation/customer_repository_provider.dart';
import 'package:urban_tanker_app/features/customer/plans/presentation/customer_plans_screen.dart';

void main() {
  testWidgets('shows one loader while plans and membership load', (
    tester,
  ) async {
    final plans = Completer<List<CustomerMembershipPlan>>();
    final membership = Completer<CustomerMembership?>();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          customerMembershipPlansProvider.overrideWith((ref) => plans.future),
          customerMembershipProvider.overrideWith((ref) => membership.future),
        ],
        child: const MaterialApp(home: CustomerPlansScreen()),
      ),
    );

    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    plans.complete(const []);
    membership.complete(null);
    await tester.pumpAndSettle();
  });
}
