import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../core/notifications/push_notification_service.dart';
import '../core/notifications/notification_destination.dart';
import '../features/auth/presentation/auth_controller.dart';
import 'app_router.dart';

class UrbanTankerApp extends ConsumerWidget {
  const UrbanTankerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notificationService = ref.watch(pushNotificationServiceProvider);
    final router = ref.watch(appRouterProvider);
    final authState = ref.watch(authControllerProvider);
    ref.listen(authControllerProvider, (previous, next) {
      final session = next.asData?.value;
      if (session?.userId case final String userId) {
        unawaited(notificationService.identifyUser(userId));
      }
    });
    notificationService.onNotificationTap = (data) {
      final session = ref.read(authControllerProvider).asData?.value;
      if (session == null) return;
      router.go(notificationDestinationFor(session, data));
    };
    unawaited(notificationService.initialize());
    final restoredUserId = authState.asData?.value?.userId;
    if (restoredUserId != null) {
      unawaited(notificationService.identifyUser(restoredUserId));
    }

    return MaterialApp.router(
      title: 'Urban Tanker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
