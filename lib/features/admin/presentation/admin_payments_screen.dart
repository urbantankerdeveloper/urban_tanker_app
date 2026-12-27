import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_management.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminPaymentsScreen extends ConsumerStatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  ConsumerState<AdminPaymentsScreen> createState() =>
      _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends ConsumerState<AdminPaymentsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this);
  int _paymentPage = 1;
  int _payoutPage = 1;
  bool _attentionOnly = false;
  DateTime _settlementFrom = DateTime.now().subtract(const Duration(days: 7));
  DateTime _settlementTo = DateTime.now();
  bool _settling = false;
  String? _busyId;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const AdminPageHeader(
        title: 'Payments',
        subtitle: 'Reconcile transactions, refunds and vendor payouts',
      ),
      TabBar(
        controller: _tabs,
        labelColor: adminPrimary,
        tabs: const [
          Tab(text: 'Payments'),
          Tab(text: 'Payouts'),
        ],
      ),
      Expanded(
        child: TabBarView(
          controller: _tabs,
          children: [_payments(), _payouts()],
        ),
      ),
    ],
  );

  Widget _payments() {
    final query = (page: _paymentPage, attentionOnly: _attentionOnly);
    final payments = ref.watch(adminPaymentsProvider(query));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilterChip(
                  label: const Text('Needs attention'),
                  selected: _attentionOnly,
                  onSelected: (value) => setState(() {
                    _attentionOnly = value;
                    _paymentPage = 1;
                  }),
                  selectedColor: const Color(0xFFD7E9E9),
                ),
                TextButton.icon(
                  onPressed: payments.asData?.value.rows.isEmpty == false
                      ? () => _exportPayments(payments.asData!.value.rows)
                      : null,
                  icon: const Icon(Icons.download_outlined),
                  label: const Text('Export'),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async => ref.invalidate(adminPaymentsProvider(query)),
            child: AdminAsyncBody(
              value: payments,
              onRetry: () => ref.invalidate(adminPaymentsProvider(query)),
              builder: (data) => data.rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No payments found',
                            detail: 'Payments matching these filters will appear here.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      itemCount: data.rows.length + 1,
                      itemBuilder: (context, index) {
                        if (index == data.rows.length) {
                          return _pagination(
                            data.total,
                            data.pageSize,
                            _paymentPage,
                            (page) => setState(() => _paymentPage = page),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _paymentCard(data.rows[index]),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _paymentCard(AdminRecord payment) {
    final id = _string(payment['id']);
    final amount = _num(payment['amount_paise']);
    final refunded = _num(payment['refunded_paise']);
    final status = _string(payment['status'], 'unknown');
    final refundable = status == 'paid' && amount > refunded;
    return AdminContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _currency(amount),
                  style: const TextStyle(
                    color: adminInk,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusLabel(status),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Booking ${_short(_string(payment['booking_id']))} · ${_string(payment['method'], _string(payment['provider']))}',
            style: const TextStyle(color: adminMuted),
          ),
          if (refunded > 0)
            Text(
              'Refunded ${_currency(refunded)}',
              style: const TextStyle(color: adminMuted),
            ),
          Text(
            'Created ${_dateTime(payment['created_at'])}',
            style: const TextStyle(color: adminMuted),
          ),
          if (_string(payment['reconciliation_note']).isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _string(payment['reconciliation_note']),
              style: const TextStyle(color: adminWarning),
            ),
          ],
          if (refundable) ...[
            const SizedBox(height: 10),
            adminActionButton(
              label: _busyId == id ? 'Processing…' : 'Refund remaining',
              outlined: true,
              onPressed: _busyId == id
                  ? null
                  : () => _refund(payment, (amount - refunded) / 100),
            ),
          ],
        ],
      ),
    );
  }

  Widget _payouts() {
    final payouts = ref.watch(adminPayoutsProvider(_payoutPage));
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: _settlementControls(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: payouts.asData?.value.rows.isEmpty == false
                  ? () => _exportPayouts(payouts.asData!.value.rows)
                  : null,
              icon: const Icon(Icons.download_outlined),
              label: const Text('Export payouts'),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async =>
                ref.invalidate(adminPayoutsProvider(_payoutPage)),
            child: AdminAsyncBody(
              value: payouts,
              onRetry: () => ref.invalidate(adminPayoutsProvider(_payoutPage)),
              builder: (data) => data.rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No payouts found',
                            detail: 'Vendor settlements will appear here.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                      itemCount: data.rows.length + 1,
                      itemBuilder: (context, index) {
                        if (index == data.rows.length) {
                          return _pagination(
                            data.total,
                            data.pageSize,
                            _payoutPage,
                            (page) => setState(() => _payoutPage = page),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _payoutCard(data.rows[index]),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _settlementControls() => AdminContentCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AdminSectionTitle('Settle delivered bookings'),
        Row(
          children: [
            Expanded(
              child: _datePicker(
                'From',
                _settlementFrom,
                (value) => setState(() => _settlementFrom = value),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _datePicker(
                'To',
                _settlementTo,
                (value) => setState(() => _settlementTo = value),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        adminActionButton(
          label: _settling ? 'Preparing…' : 'Prepare payout batch',
          onPressed: _settling ? null : _settle,
        ),
      ],
    ),
  );

  Widget _datePicker(
    String label,
    DateTime date,
    ValueChanged<DateTime> onSelected,
  ) => OutlinedButton(
    onPressed: () async {
      final selected = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
      );
      if (selected != null) onSelected(selected);
    },
    child: Text('$label · ${DateFormat('dd MMM').format(date)}'),
  );

  Widget _payoutCard(AdminRecord payout) {
    final id = _string(payout['id']);
    final status = _string(payout['status'], 'pending');
    final nextStatus = switch (status) {
      'pending' => 'processing',
      'processing' => 'paid',
      _ => null,
    };
    return AdminContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '₹${_num(payout['amount']).toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: adminInk,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _StatusLabel(status),
            ],
          ),
          Text(
            'Vendor ${_short(_string(payout['vendor_id']))}',
            style: const TextStyle(color: adminMuted),
          ),
          Text(
            '${_date(payout['period_start'])} – ${_date(payout['period_end'])}',
            style: const TextStyle(color: adminMuted),
          ),
          if (nextStatus != null) ...[
            const SizedBox(height: 10),
            adminActionButton(
              label: _busyId == id ? 'Saving…' : 'Mark $nextStatus',
              onPressed: _busyId == id
                  ? null
                  : () => _updatePayout(id, nextStatus),
            ),
          ],
        ],
      ),
    );
  }

  Widget _pagination(
    int total,
    int pageSize,
    int page,
    ValueChanged<int> onChanged,
  ) {
    final last = (total / pageSize).ceil().clamp(1, 999999);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text('Page $page of $last', style: const TextStyle(color: adminMuted)),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous page',
              onPressed: page > 1 ? () => onChanged(page - 1) : null,
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: 'Next page',
              onPressed: page < last ? () => onChanged(page + 1) : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _refund(AdminRecord payment, double remainingRupees) async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Refund payment?'),
        content: Text(
          'Refund the remaining ₹${remainingRupees.toStringAsFixed(2)} to the original payment method?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep payment'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Refund'),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    final id = _string(payment['id']);
    await _runAction(id, () async {
      await ref
          .read(adminRepositoryProvider)
          .refundPayment(paymentId: id, amountRupees: remainingRupees);
      ref.invalidate(
        adminPaymentsProvider((
          page: _paymentPage,
          attentionOnly: _attentionOnly,
        )),
      );
    }, 'Refund submitted.');
  }

  Future<void> _updatePayout(String id, String status) async {
    await _runAction(id, () async {
      await ref
          .read(adminManagementRepositoryProvider)
          .updatePayoutStatus(id, status);
      ref.invalidate(adminPayoutsProvider(_payoutPage));
    }, 'Payout status updated.');
  }

  Future<void> _settle() async {
    if (_settlementFrom.isAfter(_settlementTo)) {
      _message('Choose a valid settlement date range.');
      return;
    }
    setState(() => _settling = true);
    try {
      final rows = await ref
          .read(adminManagementRepositoryProvider)
          .settlePayouts(from: _settlementFrom, to: _settlementTo);
      ref.invalidate(adminPayoutsProvider(_payoutPage));
      if (mounted) {
        _message(
          'Prepared ${rows.length} payout${rows.length == 1 ? '' : 's'}.',
        );
      }
    } catch (error) {
      if (mounted) {
        _message(
          adminErrorMessage(error, 'Could not prepare payouts. Please retry.'),
        );
      }
    } finally {
      if (mounted) setState(() => _settling = false);
    }
  }

  Future<void> _exportPayments(List<AdminRecord> rows) async {
    const columns = [
      'id',
      'booking_id',
      'amount_paise',
      'status',
      'method',
      'refunded_paise',
      'captured_at',
      'created_at',
      'reconciliation_note',
    ];
    await _copyCsv(columns, rows);
  }

  Future<void> _exportPayouts(List<AdminRecord> rows) async {
    const columns = [
      'id',
      'vendor_id',
      'amount',
      'status',
      'period_start',
      'period_end',
      'provider_reference',
    ];
    await _copyCsv(columns, rows);
  }

  Future<void> _copyCsv(List<String> columns, List<AdminRecord> rows) async {
    final csv = <String>[
      columns.join(','),
      for (final row in rows)
        columns.map((column) => _csvCell(row[column])).join(','),
    ].join('\r\n');
    try {
      await Clipboard.setData(ClipboardData(text: csv));
      if (mounted) _message('CSV copied to clipboard.');
    } on PlatformException {
      if (mounted) _message('Could not copy the CSV export.');
    }
  }

  Future<void> _runAction(
    String id,
    Future<void> Function() action,
    String success,
  ) async {
    setState(() => _busyId = id);
    try {
      await action();
      if (mounted) _message(success);
    } catch (error) {
      if (mounted) {
        _message(
          adminErrorMessage(error, 'The payment action failed. Please retry.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel(this.status);
  final String status;

  @override
  Widget build(BuildContext context) => Text(
    status.toUpperCase().replaceAll('_', ' '),
    style: TextStyle(
      color: status == 'paid' || status == 'captured'
          ? adminSuccess
          : status == 'failed'
          ? adminDanger
          : adminWarning,
      fontWeight: FontWeight.w700,
    ),
  );
}

String _string(Object? value, [String fallback = '']) =>
    value is String && value.isNotEmpty ? value : fallback;

num _num(Object? value) => value is num ? value : 0;

String _currency(Object? paise) => '₹${(_num(paise) / 100).toStringAsFixed(2)}';

String _short(String value) =>
    value.length > 12 ? '${value.substring(0, 8)}…' : value;

String _dateTime(Object? value) {
  final parsed = DateTime.tryParse(_string(value));
  return parsed == null
      ? 'Not available'
      : DateFormat('dd MMM, HH:mm').format(parsed.toLocal());
}

String _date(Object? value) {
  final parsed = DateTime.tryParse(_string(value));
  return parsed == null ? 'Not set' : DateFormat('dd MMM yyyy').format(parsed);
}

String _csvCell(Object? value) {
  var text = '${value ?? ''}';
  if (RegExp(r'^[\s]*[=+\-@]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}
