import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../core/config/app_config.dart';
import '../../../core/storage/session_token_store.dart';
import '../../auth/domain/entities/auth_session.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/admin_dashboard.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() =>
      _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  io.Socket? _socket;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_connectAdminEvents());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 45),
      (_) => ref.invalidate(adminDashboardProvider),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _socket
      ?..disconnect()
      ..dispose();
    super.dispose();
  }

  Future<void> _connectAdminEvents() async {
    final socketUrl = ref.read(appConfigProvider).socketBaseUrl;
    if (socketUrl.isEmpty) return;
    final token = await ref.read(sessionTokenStoreProvider).readAccessToken();
    if (!mounted || token == null || token.isEmpty) return;
    final socket = io.io(
      socketUrl,
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .build(),
    );
    _socket = socket;
    socket
      ..onConnect((_) => ref.invalidate(adminDashboardProvider))
      ..on('booking.updated', (_) => ref.invalidate(adminDashboardProvider))
      ..on('driver.access_issue.created', (_) {
        ref.invalidate(adminDashboardProvider);
      })
      ..onConnectError((_) {
        debugPrint('Admin dashboard realtime connection failed.');
      })
      ..connect();
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(adminDashboardProvider);
    final role = ref.watch(authControllerProvider).asData?.value?.adminRole;
    final canSeeOperations =
        role == AdminRole.operations || role == AdminRole.superAdmin;
    final canSeeReports = role == AdminRole.superAdmin;
    final date = DateFormat('EEE, d MMM').format(DateTime.now());
    return Column(
      children: [
        AdminPageHeader(
          title: 'Dashboard',
          subtitle: 'Today, $date',
          action: IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push<void>('/admin/notifications'),
            icon: const Icon(Icons.notifications_none, color: Colors.white),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async => ref.invalidate(adminDashboardProvider),
            child: AdminAsyncBody(
              value: dashboard,
              onRetry: () => ref.invalidate(adminDashboardProvider),
              builder: (data) => ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  _metrics(data.summary),
                  const SizedBox(height: 18),
                  if (canSeeOperations) ...[
                    const AdminSectionTitle('Needs action'),
                    if (data.actionItems.isEmpty)
                      const AdminContentCard(
                        child: AdminEmptyState(
                          title: 'Nothing needs attention',
                          detail: 'New unassigned orders and delivery exceptions will appear here.',
                        ),
                      )
                    else
                      for (final item in data.actionItems.take(5))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _ActionCard(
                            item: item,
                            onTap: item.bookingId == null
                                ? null
                                : () => context.push(
                                    '/admin/bookings/${Uri.encodeComponent(item.bookingId!)}',
                                  ),
                          ),
                        ),
                  ] else ...[
                    const AdminSectionTitle('Needs action'),
                    if (data.summary.failedPayments == 0)
                      const AdminContentCard(
                        child: AdminEmptyState(
                          title: 'No failed payments',
                          detail: 'Payment issues will appear here for review.',
                        ),
                      )
                    else
                      _SummaryActionCard(
                        title: 'Failed payments',
                        detail:
                            '${data.summary.failedPayments} payment${data.summary.failedPayments == 1 ? '' : 's'} need review',
                        action: 'Review',
                        onTap: () => context.go('/admin/payments'),
                      ),
                  ],
                  const SizedBox(height: 8),
                  AdminContentCard(
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Live fleet',
                                style: TextStyle(
                                  color: adminInk,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                'See available vehicles and active trips',
                                style: TextStyle(color: adminMuted),
                              ),
                            ],
                          ),
                        ),
                        if (canSeeOperations)
                          TextButton(
                            onPressed: () => context.go('/admin/live-map'),
                            child: const Text('Open'),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (canSeeReports)
                    AdminContentCard(
                      child: Row(
                        children: [
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Reports',
                                  style: TextStyle(
                                    color: adminInk,
                                    fontSize: 17,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  'Revenue and partner performance',
                                  style: TextStyle(color: adminMuted),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.go('/admin/reports'),
                            child: const Text('Open'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _metrics(AdminDashboardSummary summary) {
    return GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.55,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _MetricCard(value: summary.todayBookings.toString(), label: 'Bookings'),
        _MetricCard(
          value: NumberFormat.currency(
            locale: 'en_IN',
            symbol: '₹',
            decimalDigits: 0,
          ).format(summary.todayRevenuePaise / 100),
          label: 'Revenue',
        ),
        _MetricCard(
          value: summary.onlineVehicles.toString(),
          label: 'Vehicles online',
        ),
        _MetricCard(
          value: summary.pendingPartnerApplications.toString(),
          label: 'Pending approvals',
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AdminContentCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                color: adminInk,
                fontSize: 25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: adminMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.item, required this.onTap});

  final AdminActionItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final statusColor = item.title.toLowerCase().contains('delivery')
        ? adminDanger
        : adminWarning;
    return AdminContentCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.reference == null
                          ? item.title
                          : '${item.reference} · ${item.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: adminInk,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (item.detail.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        item.detail,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: adminMuted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                item.title.toLowerCase().contains('unassigned')
                    ? 'Assign'
                    : 'Review',
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryActionCard extends StatelessWidget {
  const _SummaryActionCard({
    required this.title,
    required this.detail,
    required this.action,
    required this.onTap,
  });

  final String title;
  final String detail;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AdminContentCard(
      padding: EdgeInsets.zero,
      child: ListTile(
        onTap: onTap,
        title: Text(
          title,
          style: const TextStyle(color: adminInk, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(detail),
        trailing: Text(
          action,
          style: const TextStyle(
            color: adminPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
