import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:urban_tanker_app/core/config/app_config.dart';
import 'package:urban_tanker_app/core/theme/app_shad_theme.dart';
import 'package:urban_tanker_app/core/theme/app_theme.dart';
import 'package:urban_tanker_app/core/widgets/primary_button.dart';
import 'package:urban_tanker_app/core/theme/partner_theme_tokens.dart';
import 'package:urban_tanker_app/features/auth/data/mock_auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_screen.dart';

import 'helpers/pump_urban_tanker_app.dart';

void main() {
  testWidgets('delivery partner login uses the partner theme', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(MockAuthRepository()),
        ],
        child: ShadTheme(
          data: AppShadTheme.partner,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AuthScreen(
              isPartner: true,
              initialPartnerRole: UserRole.deliveryPartner,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in with email or username'), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('Sign in with email or username')))
          .extension<PartnerThemeTokens>(),
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('customer can sign in with email and password', (tester) async {
    await pumpUrbanTankerApp(tester);

    expect(
      find.text('Tanker services, booked and tracked in one place.'),
      findsOneWidget,
    );
    expect(find.text('Continue with Email or Username'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue with Email or Username'));
    await tester.tap(find.text('Continue with Email or Username'));
    await tester.pumpAndSettle();

    expect(find.text('Log in with email or username'), findsOneWidget);
    await tester.enterText(
      find.byType(ShadInputFormField).at(0),
      'customer@example.com',
    );
    await tester.enterText(find.byType(ShadInputFormField).at(1), 'password');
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

    await tester.enterText(find.byType(ShadInputFormField).first, '123');
    await tester.pumpAndSettle();

    final sendButton = tester.widget<PrimaryButton>(
      find.widgetWithText(PrimaryButton, 'Send code  →'),
    );
    expect(sendButton.onPressed, isNull);
  });

  testWidgets('customer can verify a mobile OTP', (tester) async {
    await pumpUrbanTankerApp(tester);

    await tester.enterText(find.byType(ShadInputFormField).first, '9876543210');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.textContaining('Send code'));
    await tester.tap(find.textContaining('Send code'));
    await tester.pumpAndSettle();

    expect(find.text('Verify your mobile number'), findsOneWidget);
    await tester.enterText(find.byType(ShadInputFormField).last, '123456');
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
