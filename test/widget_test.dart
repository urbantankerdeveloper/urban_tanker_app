import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/core/config/app_config.dart';

import 'helpers/pump_urban_tanker_app.dart';

void main() {
  testWidgets('customer can sign in with email and password', (tester) async {
    await pumpUrbanTankerApp(tester);

    expect(
      find.text('Tanker services, booked and tracked in one place.'),
      findsOneWidget,
    );
    expect(find.text('Continue with email or username'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue with email or username'));
    await tester.tap(find.text('Continue with email or username'));
    await tester.pumpAndSettle();

    expect(find.text('Log in with email or username'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'customer@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    if (find.text('Set up a 4-digit MPIN').evaluate().isNotEmpty) {
      await tester.ensureVisible(find.text('Set up later'));
      await tester.tap(find.text('Set up later'));
      await tester.pumpAndSettle();
    }

    expect(find.text('What service do you need today?'), findsOneWidget);
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('mobile login validates the ten-digit number', (tester) async {
    await pumpUrbanTankerApp(tester);

    await tester.enterText(find.byType(TextFormField).first, '123');
    await tester.pumpAndSettle();

    final sendButton = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Send code  →'),
    );
    expect(sendButton.onPressed, isNull);
  });

  testWidgets('customer can verify a mobile OTP', (tester) async {
    await pumpUrbanTankerApp(tester);

    await tester.enterText(find.byType(TextFormField).first, '9876543210');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Send code'));
    await tester.tap(find.textContaining('Send code'));
    await tester.pumpAndSettle();

    expect(find.text('Verify your mobile number'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '123456');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verify code'));
    await tester.pumpAndSettle();

    if (find.text('Set up a 4-digit MPIN').evaluate().isNotEmpty) {
      await tester.ensureVisible(find.text('Set up later'));
      await tester.tap(find.text('Set up later'));
      await tester.pumpAndSettle();
    }

    expect(find.text('What service do you need today?'), findsOneWidget);
  });

  test('defaults to the local API in development', () {
    expect(AppConfig.fromEnvironment().apiBaseUrl, 'http://localhost:8080/api');
  });
}
