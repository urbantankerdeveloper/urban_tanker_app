import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';

final pushNotificationServiceProvider = Provider<PushNotificationService>((
  ref,
) {
  final service = PushNotificationService(
    appId: ref.watch(appConfigProvider).oneSignalAppId,
    dio: ref.watch(apiClientProvider).dio,
  );
  ref.onDispose(service.dispose);
  return service;
});

class PushNotificationService {
  PushNotificationService({required this.appId, required this.dio});

  final String appId;
  final Dio dio;

  Future<void>? _initialization;
  bool _initialized = false;
  String? _activeUserId;
  final Set<String> _registeredSubscriptions = {};
  final Set<String> _registrationsInFlight = {};
  final Set<String> _seenNotificationEvents = {};
  void Function(Map<String, dynamic> data)? onNotificationTap;

  Future<void> initialize() {
    return _initialization ??= _initialize();
  }

  Future<void> _initialize() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      debugPrint('Mobile push notifications are unavailable on this platform.');
      return;
    }
    if (appId.trim().isEmpty) {
      debugPrint(
        'Push notifications are disabled. Set ONESIGNAL_APP_ID in .env.',
      );
      return;
    }

    try {
      await OneSignal.initialize(appId.trim());
      OneSignal.User.pushSubscription.addObserver(_onSubscriptionChanged);
      OneSignal.Notifications.addClickListener(_onNotificationClick);
      _initialized = true;
    } on PlatformException catch (error) {
      debugPrint('Push notification initialization failed: ${error.message}');
    }
  }

  Future<void> identifyUser(String userId) async {
    if (userId.trim().isEmpty) return;
    await initialize();
    if (!_initialized) return;

    if (_activeUserId != userId) {
      try {
        await OneSignal.login(userId);
        _activeUserId = userId;
      } on PlatformException catch (error) {
        debugPrint(
          'Push notification user identification failed: ${error.message}',
        );
      }
    }

    try {
      if (!OneSignal.Notifications.permission &&
          await OneSignal.Notifications.canRequest()) {
        await OneSignal.Notifications.requestPermission(false);
      }
    } on PlatformException catch (error) {
      debugPrint(
        'Push notification permission request failed: ${error.message}',
      );
    }

    await _registerCurrentSubscription();
  }

  Future<void> unregisterCurrentDevice() async {
    final userId = _activeUserId;
    final subscriptionId = OneSignal.User.pushSubscription.id;
    if (!_initialized || userId == null) return;

    if (subscriptionId != null) {
      await _unregisterDevice(subscriptionId, userId);
      _registeredSubscriptions.remove('$userId:$subscriptionId');
    }
    _activeUserId = null;
    try {
      await OneSignal.logout();
    } on PlatformException catch (error) {
      debugPrint('Push notification sign-out failed: ${error.message}');
    }
  }

  void _onSubscriptionChanged(OSPushSubscriptionChangedState state) {
    final userId = _activeUserId;
    final previousId = state.previous.id;
    final current = state.current;
    final currentId = current.id;
    if (userId == null) return;

    if (previousId != null && previousId != currentId) {
      unawaited(_unregisterDevice(previousId, userId));
    }
    if (current.optedIn && currentId != null) {
      unawaited(_registerDevice(currentId, userId));
    }
  }

  Future<void> _registerCurrentSubscription() async {
    final userId = _activeUserId;
    final subscription = OneSignal.User.pushSubscription;
    final subscriptionId = subscription.id;
    if (userId == null ||
        subscription.optedIn != true ||
        subscriptionId == null ||
        subscriptionId.isEmpty) {
      return;
    }
    await _registerDevice(subscriptionId, userId);
  }

  Future<void> _registerDevice(String subscriptionId, String userId) async {
    final key = '$userId:$subscriptionId';
    if (_registeredSubscriptions.contains(key) ||
        !_registrationsInFlight.add(key)) {
      return;
    }

    try {
      await dio.post<Object?>(
        '/devices/register',
        data: {
          'token': subscriptionId,
          'platform': defaultTargetPlatform == TargetPlatform.iOS
              ? 'ios'
              : 'android',
        },
      );
      _registeredSubscriptions.add(key);
    } on DioException catch (error) {
      debugPrint(
        'Push device registration failed '
        '(${error.response?.statusCode ?? error.type.name}).',
      );
    } finally {
      _registrationsInFlight.remove(key);
    }
  }

  Future<void> _unregisterDevice(String subscriptionId, String userId) async {
    try {
      await dio.delete<Object?>(
        '/devices/register',
        data: {'token': subscriptionId},
      );
      _registeredSubscriptions.remove('$userId:$subscriptionId');
    } on DioException catch (error) {
      debugPrint(
        'Push device deactivation failed '
        '(${error.response?.statusCode ?? error.type.name}).',
      );
    }
  }

  void _onNotificationClick(OSNotificationClickEvent event) {
    final data = event.notification.additionalData;
    if (data == null) return;
    final eventId =
        data['eventId'] ?? data['event_id'] ?? data['notificationId'];
    if (eventId is String && eventId.isNotEmpty) {
      if (_seenNotificationEvents.contains(eventId)) return;
      _seenNotificationEvents.add(eventId);
      if (_seenNotificationEvents.length > 100) {
        _seenNotificationEvents.remove(_seenNotificationEvents.first);
      }
    }
    onNotificationTap?.call(data);
  }

  void dispose() {
    if (!_initialized) return;
    OneSignal.User.pushSubscription.removeObserver(_onSubscriptionChanged);
    OneSignal.Notifications.removeClickListener(_onNotificationClick);
  }
}
