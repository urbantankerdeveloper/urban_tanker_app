import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:urban_tanker_app/app/app_router.dart';
import 'package:urban_tanker_app/core/theme/app_shad_theme.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_screen.dart';

void main() {
  testWidgets('starts on sign-in after the branded splash', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_SignedOutAuthController.new),
          appRouterProvider.overrideWithValue(
            GoRouter(
              initialLocation: '/auth/customer',
              routes: [
                GoRoute(
                  path: '/auth/customer',
                  builder: (_, _) => const AuthScreen(isPartner: false),
                ),
              ],
            ),
          ),
        ],
        child: ShadTheme(
          data: AppShadTheme.light,
          child: Consumer(
            builder: (context, ref, _) => MaterialApp.router(
              builder: (context, child) => ShadAppBuilder(child: child!),
              routerConfig: ref.watch(appRouterProvider),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(find.text('Log in or sign up'), findsOneWidget);
  });
}

class _SignedOutAuthController extends AuthController {
  @override
  Future<AuthSession?> build() async => null;
}
