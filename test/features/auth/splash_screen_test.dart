import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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

  testWidgets('navigates when auth restores before the logo animation ends', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
        GoRoute(
          path: '/auth/customer',
          builder: (_, _) => const Scaffold(body: Text('Signed out')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(() => _SplashAuthController()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('Signed out'), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('retry shows a new timeout if session restore hangs again', (
    tester,
  ) async {
    final retryState = _RetryState();
    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
        GoRoute(
          path: '/auth/customer',
          builder: (_, _) => const Scaffold(body: Text('Signed out')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(
            () => _RetryableSplashAuthController(retryState),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('We could not restore your session.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.text('Urban Tanker'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('We could not restore your session.'), findsOneWidget);

    retryState.nextSession.complete(null);
    await tester.pumpAndSettle();
    expect(find.text('Signed out'), findsOneWidget);
  });

  testWidgets('can continue to sign in after session restore fails', (
    tester,
  ) async {
    final router = _splashRouter();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authControllerProvider.overrideWith(_FailedSplashAuthController.new),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    addTearDown(router.dispose);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Go to sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Signed out'), findsOneWidget);
  });
}

class _SplashAuthController extends AuthController {
  @override
  Future<AuthSession?> build() async => null;
}

class _RetryState {
  var attempts = 0;
  final nextSession = Completer<AuthSession?>();
}

class _RetryableSplashAuthController extends AuthController {
  _RetryableSplashAuthController(this.retryState);

  final _RetryState retryState;

  @override
  Future<AuthSession?> build() async {
    retryState.attempts++;
    if (retryState.attempts == 1) {
      throw StateError('Session restore failed.');
    }
    return retryState.nextSession.future;
  }
}

class _FailedSplashAuthController extends AuthController {
  @override
  Future<AuthSession?> build() async {
    throw StateError('Session restore failed.');
  }
}

GoRouter _splashRouter() => GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
    GoRoute(
      path: '/auth/customer',
      builder: (_, _) => const Scaffold(body: Text('Signed out')),
    ),
  ],
);
