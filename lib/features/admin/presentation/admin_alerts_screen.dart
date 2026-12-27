import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminAlertsScreen extends ConsumerStatefulWidget {
  const AdminAlertsScreen({super.key});

  @override
  ConsumerState<AdminAlertsScreen> createState() => _AdminAlertsScreenState();
}

class _AdminAlertsScreenState extends ConsumerState<AdminAlertsScreen> {
  int _page = 1;
  String? _status;
  String? _channel;
  String? _busyId;

  @override
  Widget build(BuildContext context) {
    final query = (page: _page, status: _status, channel: _channel);
    final alerts = ref.watch(adminNotificationOutboxProvider(query));
    return Column(
      children: [
        const AdminPageHeader(
          title: 'Alert log',
          subtitle: 'Delivery attempts and notification retries',
        ),
        SizedBox(
          height: 58,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            children: [
              _filter('All status', _status, (value) => _status = value),
              _filter('Failed', 'failed', (value) => _status = value),
              _filter(
                'Permanent failure',
                'permanent_failed',
                (value) => _status = value,
              ),
              _filter('Pending', 'pending', (value) => _status = value),
              _filter('Email', 'email', (value) => _channel = value),
              _filter('WhatsApp', 'whatsapp', (value) => _channel = value),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async =>
                ref.invalidate(adminNotificationOutboxProvider(query)),
            child: AdminAsyncBody(
              value: alerts,
              onRetry: () =>
                  ref.invalidate(adminNotificationOutboxProvider(query)),
              builder: (data) => data.rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No notifications found',
                            detail:
                                'Try changing the filters or refresh later.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: data.rows.length + 1,
                      itemBuilder: (context, index) {
                        if (index == data.rows.length) {
                          final lastPage = (data.total / data.pageSize)
                              .ceil()
                              .clamp(1, 999999);
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Page $_page of $lastPage',
                                style: const TextStyle(color: adminMuted),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Previous page',
                                    onPressed: _page > 1
                                        ? () => setState(() => _page--)
                                        : null,
                                    icon: const Icon(Icons.chevron_left),
                                  ),
                                  IconButton(
                                    tooltip: 'Next page',
                                    onPressed: _page < lastPage
                                        ? () => setState(() => _page++)
                                        : null,
                                    icon: const Icon(Icons.chevron_right),
                                  ),
                                ],
                              ),
                            ],
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _alertCard(data.rows[index]),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _filter(String label, String? value, ValueChanged<String?> update) {
    final selected = value == 'email' || value == 'whatsapp'
        ? _channel == value
        : _status == value;
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: AdminFilterChip(
        label: label,
        selected: selected,
        onTap: () => setState(() {
          final current = value == 'email' || value == 'whatsapp'
              ? _channel
              : _status;
          update(current == value ? null : value);
          _page = 1;
        }),
      ),
    );
  }

  Widget _alertCard(Map<String, Object?> alert) {
    final id = _text(alert['id']);
    final status = _text(alert['status'], 'unknown');
    final booking = alert['bookings'];
    final reference = booking is Map ? _text(booking['reference']) : '';
    final retryable = status == 'failed' || status == 'permanent_failed';
    return AdminContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _label(_text(alert['event_type'], 'Notification')),
                  style: const TextStyle(
                    color: adminInk,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _label(status),
                style: TextStyle(
                  color: retryable
                      ? adminDanger
                      : status == 'sent'
                      ? adminSuccess
                      : adminWarning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Text(
            '${_label(_text(alert['channel']))} · ${_text(alert['recipient_label'], 'Recipient hidden')}',
            style: const TextStyle(color: adminMuted),
          ),
          if (reference.isNotEmpty)
            Text(
              'Booking $reference',
              style: const TextStyle(color: adminMuted),
            ),
          Text(
            'Attempts: ${alert['attempts'] ?? 0} · ${_date(alert['created_at'])}',
            style: const TextStyle(color: adminMuted),
          ),
          if (_text(alert['last_error']).isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              _text(alert['last_error']),
              style: const TextStyle(color: adminDanger),
            ),
          ],
          if (retryable) ...[
            const SizedBox(height: 10),
            adminActionButton(
              label: _busyId == id ? 'Queueing…' : 'Resend',
              onPressed: _busyId == id ? null : () => _resend(id),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _resend(String id) async {
    setState(() => _busyId = id);
    try {
      await ref.read(adminManagementRepositoryProvider).resendNotification(id);
      ref.invalidate(
        adminNotificationOutboxProvider((
          page: _page,
          status: _status,
          channel: _channel,
        )),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification queued for retry.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              adminErrorMessage(error, 'Could not queue the notification.'),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }
}

String _text(Object? value, [String fallback = '']) =>
    value is String && value.isNotEmpty ? value : fallback;

String _label(String value) => value
    .split(RegExp(r'[_\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _date(Object? value) {
  final date = DateTime.tryParse(_text(value));
  return date == null
      ? 'Date unavailable'
      : DateFormat('dd MMM, HH:mm').format(date.toLocal());
}
