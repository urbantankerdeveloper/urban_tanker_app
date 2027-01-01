import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/domain/entities/auth_session.dart';
import '../domain/app_notification.dart';

final appNotificationRepositoryProvider = Provider<AppNotificationRepository>(
  (ref) => AppNotificationRepository(ref.watch(apiClientProvider).dio),
);

class AppNotificationRepository {
  const AppNotificationRepository(this._dio);

  final Dio _dio;

  Future<List<AppNotification>> getNotifications(UserRole role) async {
    final response = await _dio.get<Object?>(
      _pathFor(role),
      queryParameters: const {'page': 1, 'pageSize': 50},
    );
    final value = response.data;
    final rows = value is List
        ? value
        : value is Map
        ? value['rows']
        : null;
    if (rows is! List) {
      throw const FormatException('Notification list response is invalid.');
    }
    return rows
        .map((row) => AppNotification.fromJson(_map(row)))
        .toList(growable: false);
  }

  Future<void> markAsRead(UserRole role, String notificationId) async {
    await _dio.patch<Object?>(
      '${_pathFor(role)}/${Uri.encodeComponent(notificationId)}/read',
    );
  }

  String _pathFor(UserRole role) => switch (role) {
    UserRole.customer => '/customer/notifications',
    UserRole.vendor => '/vendor/notifications',
    UserRole.deliveryPartner => '/driver/notifications',
    UserRole.admin => '/admin/notifications',
  };

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException('Notification response is invalid.');
  }
}
