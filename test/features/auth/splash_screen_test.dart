import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';
import 'package:urban_tanker_app/features/auth/presentation/splash_screen.dart';

void main() {
  testWidgets('splash keeps the logo and name together', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(() => _SplashAuthController()),
        ],
        child: const MaterialApp(home: SplashScreen()),
      ),
    );

    expect(find.text('Urban Tanker'), findsOneWidget);
    expect(find.byType(Row), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

class _SplashAuthController extends AuthController {
  @override
  Future<AuthSession?> build() async => null;
}
