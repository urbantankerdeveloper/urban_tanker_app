import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/realtime/realtime_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_shad_theme.dart';
import '../core/theme/app_theme.dart';
import '../core/theme/app_theme_mode_provider.dart';
import '../core/notifications/push_notification_service.dart';
import '../core/notifications/notification_destination.dart';
import '../features/auth/domain/entities/auth_session.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'app_router.dart';

class UrbanTankerApp extends ConsumerStatefulWidget {
  const UrbanTankerApp({super.key});

  @override
  ConsumerState<UrbanTankerApp> createState() => _UrbanTankerAppState();
}

class _UrbanTankerAppState extends ConsumerState<UrbanTankerApp>
    with WidgetsBindingObserver {
  static const _secureStorage = FlutterSecureStorage();
  static const _lockAfter = Duration(minutes: 10);
  static const _sessionLockGrace = Duration(seconds: 2);
  ProviderSubscription<String?>? _authUserSubscription;
  Map<String, dynamic>? _pendingNotificationData;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final notificationService = ref.read(pushNotificationServiceProvider);
    final realtimeService = ref.read(realtimeServiceProvider);
    final router = ref.read(appRouterProvider);
    notificationService.onNotificationTap = (data) {
      final session = ref.read(authControllerProvider).asData?.value;
      if (session == null) {
        _pendingNotificationData = data;
        return;
      }
      router.go(notificationDestinationFor(session, data));
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(notificationService.initialize());
      final restoredUserId = ref
          .read(authControllerProvider)
          .asData
          ?.value
          ?.userId;
      if (restoredUserId != null) {
        unawaited(notificationService.identifyUser(restoredUserId));
      }
    });
    _authUserSubscription = ref.listenManual(
      authControllerProvider.select((state) => state.asData?.value?.userId),
      (previous, next) {
        if (next != null) {
          final pendingData = _pendingNotificationData;
          if (pendingData != null) {
            _pendingNotificationData = null;
            final session = ref.read(authControllerProvider).asData?.value;
            if (session != null) {
              router.go(notificationDestinationFor(session, pendingData));
            }
          }
          unawaited(notificationService.identifyUser(next));
          unawaited(realtimeService.connect());
        } else {
          realtimeService.disconnect();
        }
      },
      fireImmediately: false,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authUserSubscription?.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (state != AppLifecycleState.resumed) return;

    final backgroundedAt = _backgroundedAt;
    _backgroundedAt = null;
    if (backgroundedAt == null) return;
    final elapsed = DateTime.now().difference(backgroundedAt);
    if (elapsed < _lockAfter - _sessionLockGrace) return;
    unawaited(_lockAuthenticatedSession());
  }

  Future<void> _lockAuthenticatedSession() async {
    final session = ref.read(authControllerProvider).asData?.value;
    if (session == null) return;
    final roleSegment = session.role.routeSegment;
    try {
      final savedMpin = await _secureStorage.read(
        key: 'urban_tanker_${roleSegment}_mpin',
      );
      if (!mounted || savedMpin == null || savedMpin.isEmpty) return;
      final router = ref.read(appRouterProvider);
      router.go('/auth/mpin?mode=unlock&role=$roleSegment');
    } on PlatformException {
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode =
        ref.watch(appThemeModeProvider).asData?.value ?? ThemeMode.light;

    return ShadApp.custom(
      themeMode: themeMode,
      theme: AppShadTheme.light,
      darkTheme: AppShadTheme.dark,
      appBuilder: (context) => MaterialApp.router(
        title: 'Urban Tanker',
        debugShowCheckedModeBanner: false,
        themeMode: themeMode,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        routerConfig: router,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => ShadAppBuilder(
          child: Consumer(
            builder: (context, ref, _) {
              final connection = ref.watch(realtimeConnectionProvider);
              final isOffline = connection.asData?.value == false;
              if (!isOffline) return child!;
              return Stack(
                children: [
                  child!,
                  Positioned(
                    top: MediaQuery.paddingOf(context).top + 8,
                    left: 16,
                    right: 16,
                    child: Material(
                      color: AppColors.coralStrong,
                      elevation: 4,
                      borderRadius: BorderRadius.circular(12),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Text(
                          'Live updates are reconnecting...',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
