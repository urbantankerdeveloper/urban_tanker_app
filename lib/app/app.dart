import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/design_system/widgets/status_banners.dart';
import '../screens/app_lock_screen.dart';
import '../screens/public_tracking_screen.dart';
import '../services/tracking_link.dart';
import 'providers.dart';
import 'theme.dart';
import '../screens/auth_screen.dart';
import '../screens/home/home_shell.dart';
import '../screens/selfie_capture_screen.dart';
import 'auth_feature_flags.dart';
import '../core/design_system/new_ui_theme.dart';

class UrbanTankerApp extends ConsumerStatefulWidget {
  const UrbanTankerApp({super.key});

  @override
  ConsumerState<UrbanTankerApp> createState() => _UrbanTankerAppState();
}

class _UrbanTankerAppState extends ConsumerState<UrbanTankerApp>
    with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final appLinks = AppLinks();
    unawaited(appLinks.getInitialLink().then(_handleLink).catchError((_) {}));
    _linkSubscription = appLinks.uriLinkStream.listen(
      _handleLink,
      onError: (_) {},
    );
  }

  void _handleLink(Uri? uri) {
    if (!mounted || uri == null) return;
    final token = trackingTokenFromUri(uri);
    if (token == null) return;
    final navigator = _navigatorKey.currentState;
    if (navigator == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleLink(uri));
      return;
    }
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => PublicTrackingScreen(
          token: token,
          api: ref.read(appControllerProvider).api,
        ),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = ref.read(appControllerProvider);
    if (state == AppLifecycleState.paused) {
      controller.recordAppPaused();
      controller.realtime?.pause();
    } else if (state == AppLifecycleState.resumed) {
      controller.recordAppResumed();
      controller.realtime?.resume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.watch(appControllerProvider);
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Urban Tanker',
      debugShowCheckedModeBanner: false,
      theme: AuthFeatureFlags.newUiEnabled
          ? buildNewUiLightTheme()
          : buildLightTheme(),
      darkTheme: AuthFeatureFlags.newUiEnabled
          ? buildNewUiDarkTheme()
          : buildDarkTheme(),
      themeMode: controller.themeMode,
      // The lock sits above the Navigator so that pushed routes are covered too.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final disableAnimations =
            !AuthFeatureFlags.richUi || media.disableAnimations;
        return MediaQuery(
          data: media.copyWith(disableAnimations: disableAnimations),
          child: TickerMode(
            enabled: !disableAnimations,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ConnectivityBanner(child: child ?? const SizedBox.shrink()),
                if (controller.sessionLocked)
                  Positioned.fill(
                    child: AppLockOverlay(controller: controller),
                  ),
              ],
            ),
          ),
        );
      },
      home: controller.isSignedIn
          ? controller.requiresSelfie
                ? SelfieCaptureScreen(controller: controller)
                : HomeShell(controller: controller)
          : AuthScreen(controller: controller),
    );
  }
}
