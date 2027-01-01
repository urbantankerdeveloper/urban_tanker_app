import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/realtime/realtime_service.dart';
import '../core/theme/app_shad_theme.dart';
import '../core/theme/app_theme.dart';
import '../core/notifications/push_notification_service.dart';
import '../core/notifications/notification_destination.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'app_router.dart';

class UrbanTankerApp extends ConsumerStatefulWidget {
  const UrbanTankerApp({super.key});

  @override
  ConsumerState<UrbanTankerApp> createState() => _UrbanTankerAppState();
}

class _UrbanTankerAppState extends ConsumerState<UrbanTankerApp> {
  ProviderSubscription<String?>? _authUserSubscription;
  Map<String, dynamic>? _pendingNotificationData;

  @override
  void initState() {
    super.initState();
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
    _authUserSubscription?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return ShadApp.custom(
      themeMode: ThemeMode.light,
      theme: AppShadTheme.light,
      appBuilder: (context) => MaterialApp.router(
        title: 'Urban Tanker',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        routerConfig: router,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => ShadAppBuilder(child: child!),
      ),
    );
  }
}
