import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_failure.dart';
import '../../auth/domain/entities/auth_session.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/app_notification_repository.dart';
import '../domain/app_notification.dart';

class AppNotificationsScreen extends ConsumerStatefulWidget {
  const AppNotificationsScreen({super.key});

  @override
  ConsumerState<AppNotificationsScreen> createState() =>
      _AppNotificationsScreenState();
}

class _AppNotificationsScreenState
    extends ConsumerState<AppNotificationsScreen> {
  List<AppNotification> _notifications = const [];
  final Set<String> _busyIds = {};
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final session = ref.read(authControllerProvider).asData?.value;
    if (session == null) {
      setState(() {
        _loading = false;
        _error = 'Sign in to view notifications.';
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final notifications = await ref
          .read(appNotificationRepositoryProvider)
          .getNotifications(session.role);
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _loading = false;
      });
    } on DioException catch (error) {
      _setLoadError(
        error.error is ApiFailure
            ? (error.error! as ApiFailure).message
            : 'Notifications could not be loaded.',
      );
    } on FormatException catch (error) {
      _setLoadError(error.message);
    }
  }

  void _setLoadError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _loading = false;
    });
  }

  Future<void> _open(AppNotification notification) async {
    final session = ref.read(authControllerProvider).asData?.value;
    if (session == null) return;
    if (!notification.isRead) await _markRead(notification);
    if (!mounted) return;
    context.go(_destinationFor(session, notification));
  }

  Future<void> _markRead(AppNotification notification) async {
    final session = ref.read(authControllerProvider).asData?.value;
    if (session == null || notification.isRead) return;
    setState(() => _busyIds.add(notification.id));
    try {
      await ref
          .read(appNotificationRepositoryProvider)
          .markAsRead(session.role, notification.id);
      if (!mounted) return;
      setState(() {
        _notifications = _notifications
            .map(
              (item) => item.id == notification.id
                  ? item.markRead(DateTime.now())
                  : item,
            )
            .toList(growable: false);
      });
    } on DioException catch (error) {
      if (mounted) {
        final message = error.error is ApiFailure
            ? (error.error! as ApiFailure).message
            : 'Notification could not be marked as read.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _busyIds.remove(notification.id));
    }
  }

  String _destinationFor(AuthSession session, AppNotification notification) {
    final bookingId =
        notification.payload['bookingId'] ?? notification.payload['booking_id'];
    if (session.role == UserRole.admin) {
      if (bookingId is String &&
          bookingId.isNotEmpty &&
          canAccessAdminRoute(
            session.adminRole,
            '/admin/bookings/$bookingId',
          )) {
        return '/admin/bookings/${Uri.encodeComponent(bookingId)}';
      }
      return '/admin/home';
    }
    if (session.role == UserRole.vendor) return '/home/vendor';
    if (session.role == UserRole.deliveryPartner &&
        bookingId is String &&
        bookingId.isNotEmpty) {
      return switch (notification.eventType) {
        'driver_order_offer' =>
          '/driver/request/${Uri.encodeComponent(bookingId)}',
        _ => '/driver/assigned/${Uri.encodeComponent(bookingId)}',
      };
    }
    return '/home/${session.role.routeSegment}';
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).asData?.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          itemCount: _loading && _notifications.isEmpty
              ? 1
              : _error != null && _notifications.isEmpty
              ? 1
              : _notifications.isEmpty
              ? 1
              : _notifications.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            if (_loading && _notifications.isEmpty) {
              return const SizedBox(
                height: 240,
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_error != null && _notifications.isEmpty) {
              return _EmptyState(
                message: _error!,
                action: TextButton(
                  onPressed: _load,
                  child: const Text('Retry'),
                ),
              );
            }
            if (_notifications.isEmpty) {
              return const _EmptyState(
                message: 'You’re all caught up. New updates will appear here.',
              );
            }
            final notification = _notifications[index];
            final busy = _busyIds.contains(notification.id);
            return Card(
              child: ListTile(
                onTap: session == null ? null : () => _open(notification),
                leading: Icon(
                  notification.isRead
                      ? Icons.notifications_none
                      : Icons.notifications_active_outlined,
                  color: notification.isRead
                      ? Theme.of(context).colorScheme.outline
                      : Theme.of(context).colorScheme.primary,
                ),
                title: Text(
                  notification.title,
                  style: TextStyle(
                    fontWeight: notification.isRead
                        ? FontWeight.w500
                        : FontWeight.w700,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(notification.detail),
                      const SizedBox(height: 4),
                      Text(
                        notification.createdAt == null
                            ? 'Date unavailable'
                            : DateFormat('dd MMM, HH:mm')
                                  .format(notification.createdAt!.toLocal()),
                      ),
                    ],
                  ),
                ),
                trailing: notification.isRead
                    ? null
                    : IconButton(
                        tooltip: 'Mark as read',
                        onPressed: busy ? null : () => _markRead(notification),
                        icon: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.mark_email_read_outlined),
                      ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 240,
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          ?action,
        ],
      ),
    ),
  );
}
