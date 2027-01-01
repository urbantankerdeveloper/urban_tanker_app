import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_bookings.dart';
import '../domain/admin_repository.dart';
import '../../auth/domain/entities/auth_session.dart';
import '../../auth/presentation/auth_controller.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminBookingDetailScreen extends ConsumerStatefulWidget {
  const AdminBookingDetailScreen({required this.bookingId, super.key});

  final String bookingId;

  @override
  ConsumerState<AdminBookingDetailScreen> createState() =>
      _AdminBookingDetailScreenState();
}

class _AdminBookingDetailScreenState
    extends ConsumerState<AdminBookingDetailScreen> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final booking = ref.watch(adminBookingProvider(widget.bookingId));
    return Scaffold(
      backgroundColor: adminPage,
      appBar: AppBar(
        title: const Text('Booking details'),
        foregroundColor: adminInk,
        backgroundColor: adminPage,
        actions: [
          IconButton(
            onPressed: () =>
                ref.invalidate(adminBookingProvider(widget.bookingId)),
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: AdminAsyncBody(
        value: booking,
        onRetry: () => ref.invalidate(adminBookingProvider(widget.bookingId)),
        builder: _content,
      ),
    );
  }

  Widget _content(AdminBookingDetail detail) {
    final summary = detail.summary;
    final adminRole = ref
        .watch(authControllerProvider)
        .asData
        ?.value
        ?.adminRole;
    final canAssign =
        summary.status == 'pending_vendor' || summary.status == 'cancelled';
    final canReschedule = const {
      'pending_vendor',
      'vendor_assigned',
      'accepted',
    }.contains(summary.status);
    final canCancel = const {
      'pending_vendor',
      'vendor_assigned',
      'accepted',
    }.contains(summary.status);
    final payment = detail.payment;
    final canRefund =
        (adminRole == AdminRole.superAdmin || adminRole == AdminRole.finance) &&
        payment != null &&
        payment.status == 'paid' &&
        payment.remainingRefundPaise > 0;
    final statusColor = switch (summary.status) {
      'delivered' => adminSuccess,
      'cancelled' => adminDanger,
      'pending_vendor' => adminWarning,
      _ => adminPrimary,
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        AdminContentCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      summary.reference.isEmpty ? 'Booking' : summary.reference,
                      style: const TextStyle(
                        color: adminInk,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Chip(
                    label: Text(_label(summary.status)),
                    backgroundColor: statusColor.withValues(alpha: .12),
                    labelStyle: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _detailLine('Customer', summary.customerName),
              if (detail.customerPhoneMasked != null)
                _detailLine('Mobile', detail.customerPhoneMasked!),
              _detailLine('Service', _label(summary.serviceCode)),
              _detailLine('Capacity', _capacity(summary.capacityLitres)),
              _detailLine('Address', summary.address),
              _detailLine('Scheduled', _dateTime(summary.scheduledFor)),
              _detailLine('Created', _dateTime(summary.createdAt)),
              _detailLine('Amount', _rupees(summary.amountPaise)),
              if (summary.vendorName != null)
                _detailLine('Partner', summary.vendorName!),
              if (detail.vehicleRegistration != null)
                _detailLine('Vehicle', detail.vehicleRegistration!),
              if (detail.driverName != null)
                _detailLine('Driver', detail.driverName!),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (canAssign || canReschedule || canCancel || canRefund) ...[
          const AdminSectionTitle('Actions'),
          if (canAssign)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: adminActionButton(
                label: summary.status == 'cancelled'
                    ? 'Reassign booking'
                    : 'Assign partner and vehicle',
                onPressed: _busy ? null : () => _assign(detail),
              ),
            ),
          if (canReschedule)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: adminActionButton(
                label: 'Reschedule',
                outlined: true,
                onPressed: _busy ? null : () => _reschedule(detail),
              ),
            ),
          if (canCancel)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: adminActionButton(
                label: 'Cancel booking',
                destructive: true,
                outlined: true,
                onPressed: _busy ? null : () => _cancel(detail, canRefund),
              ),
            ),
          if (!canCancel && canRefund)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: adminActionButton(
                label:
                    'Issue refund · ${_rupees(payment.remainingRefundPaise)}',
                destructive: true,
                outlined: true,
                onPressed: _busy ? null : () => _refund(payment),
              ),
            ),
          if (detail.driverId != null)
            adminActionButton(
              label: 'View driver contact',
              outlined: true,
              onPressed: _busy ? null : () => _showDriverContact(detail),
            ),
          const SizedBox(height: 8),
        ],
        if (payment != null) ...[
          const AdminSectionTitle('Payment'),
          AdminContentCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _detailLine('Status', _label(payment.status)),
                _detailLine('Method', payment.method ?? 'Not available'),
                _detailLine('Paid', _rupees(payment.amountPaise)),
                _detailLine('Refunded', _rupees(payment.refundedPaise)),
                _detailLine('Remaining', _rupees(payment.remainingRefundPaise)),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        const AdminSectionTitle('Booking history'),
        AdminContentCard(
          child: detail.events.isEmpty
              ? const AdminEmptyState(
                  title: 'No history yet',
                  detail: 'Booking updates will appear here.',
                )
              : Column(
                  children: [
                    for (final event in detail.events)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.history, color: adminPrimary),
                        title: Text(
                          event.fromStatus == null
                              ? _label(event.toStatus)
                              : '${_label(event.fromStatus!)} → ${_label(event.toStatus)}',
                        ),
                        subtitle: Text(
                          [
                            if (event.note != null && event.note!.isNotEmpty)
                              event.note!,
                            if (event.createdAt != null)
                              _dateTime(event.createdAt),
                          ].join(' · '),
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        const AdminSectionTitle('Customer notifications'),
        AdminContentCard(
          child: detail.notifications.isEmpty
              ? const AdminEmptyState(
                  title: 'No notification history',
                  detail: 'Notification delivery updates will appear here.',
                )
              : Column(
                  children: [
                    for (final notification in detail.notifications)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          notification.status == 'sent'
                              ? Icons.mark_email_read_outlined
                              : Icons.notifications_outlined,
                          color: notification.status == 'sent'
                              ? adminSuccess
                              : adminMuted,
                        ),
                        title: Text(
                          '${_label(notification.channel)} · ${_label(notification.status)}',
                        ),
                        subtitle: Text(
                          notification.sentAt != null
                              ? 'Sent ${_dateTime(notification.sentAt)}'
                              : notification.failedAt != null
                              ? 'Failed ${_dateTime(notification.failedAt)}'
                              : 'Awaiting delivery',
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _assign(AdminBookingDetail detail) async {
    final assigned = await showDialog<bool>(
      context: context,
      builder: (context) => _AssignmentDialog(
        booking: detail,
        requiresReason:
            detail.vendorId != null ||
            detail.vehicleId != null ||
            detail.driverId != null,
      ),
    );
    if (assigned == true) _showMessage('Booking assignment saved.');
  }

  Future<void> _reschedule(AdminBookingDetail detail) async {
    final result = await showDialog<({DateTime scheduledFor, String reason})?>(
      context: context,
      builder: (context) =>
          _RescheduleDialog(initial: detail.summary.scheduledFor),
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(adminRepositoryProvider)
          .rescheduleBooking(
            bookingId: detail.id,
            scheduledFor: result.scheduledFor,
            reason: result.reason,
          );
      ref.invalidate(adminBookingProvider(detail.id));
      ref.invalidate(adminBookingsProvider);
      _showMessage('Booking rescheduled and customer notified.');
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel(AdminBookingDetail detail, bool canRefund) async {
    final result = await showDialog<({String reason, bool refund})?>(
      context: context,
      builder: (context) => _CancelDialog(
        canRefund: canRefund,
        refundAmount: detail.payment?.remainingRefundPaise ?? 0,
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _busy = true);
    var cancelled = false;
    try {
      await ref
          .read(adminRepositoryProvider)
          .cancelBooking(bookingId: detail.id, reason: result.reason);
      cancelled = true;
      if (result.refund && detail.payment != null) {
        await ref
            .read(adminRepositoryProvider)
            .refundPayment(
              paymentId: detail.payment!.id,
              amountRupees: detail.payment!.remainingRefundPaise / 100,
            );
      }
      ref.invalidate(adminBookingProvider(detail.id));
      ref.invalidate(adminBookingsProvider);
      _showMessage(
        result.refund
            ? 'Booking cancelled and refund requested.'
            : 'Booking cancelled.',
      );
    } catch (error) {
      ref.invalidate(adminBookingProvider(detail.id));
      ref.invalidate(adminBookingsProvider);
      _showMessage(
        cancelled
            ? 'Booking cancelled, but the refund failed: ${_errorMessage(error)}'
            : _errorMessage(error),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _refund(AdminBookingPayment payment) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Issue refund?'),
        content: Text(
          'Refund ${_rupees(payment.remainingRefundPaise)} to the original payment method?',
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
    if (confirm != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(adminRepositoryProvider)
          .refundPayment(
            paymentId: payment.id,
            amountRupees: payment.remainingRefundPaise / 100,
          );
      ref.invalidate(adminBookingProvider(widget.bookingId));
      _showMessage('Refund requested.');
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showDriverContact(AdminBookingDetail detail) async {
    setState(() => _busy = true);
    try {
      final contact = await ref
          .read(adminRepositoryProvider)
          .getDriverContact(detail.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(contact.name),
          content: SelectableText(contact.phone),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _AssignmentDialog extends ConsumerStatefulWidget {
  const _AssignmentDialog({
    required this.booking,
    required this.requiresReason,
  });

  final AdminBookingDetail booking;
  final bool requiresReason;

  @override
  ConsumerState<_AssignmentDialog> createState() => _AssignmentDialogState();
}

class _AssignmentDialogState extends ConsumerState<_AssignmentDialog> {
  final _reason = TextEditingController();
  String? _selectedVehicle;
  bool _submitting = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(adminEligibleVehiclesProvider(widget.booking.id));
    return AlertDialog(
      title: const Text('Assign booking'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdminAsyncBody(
                value: options,
                onRetry: () => ref.invalidate(
                  adminEligibleVehiclesProvider(widget.booking.id),
                ),
                builder: (rows) => rows.isEmpty
                    ? const AdminEmptyState(
                        title: 'No vehicles available',
                        detail: 'No candidate vehicles were found.',
                      )
                    : Column(
                        children: [
                          for (final option in rows)
                            ListTile(
                              enabled: option.eligible,
                              onTap: option.eligible
                                  ? () => setState(
                                      () => _selectedVehicle = option.vehicleId,
                                    )
                                  : null,
                              leading: Icon(
                                _selectedVehicle == option.vehicleId
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: option.eligible
                                    ? adminPrimary
                                    : adminMuted,
                              ),
                              title: Text(
                                '${option.registrationNumber} · ${option.vendorName}',
                              ),
                              subtitle: Text(
                                option.eligible
                                    ? '${option.driverName ?? 'Driver'} · ${option.distanceKm == null ? 'Distance unavailable' : '${option.distanceKm} km'}'
                                    : option.reason ?? 'Not eligible',
                              ),
                            ),
                        ],
                      ),
              ),
              if (widget.requiresReason) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _reason,
                  maxLength: 500,
                  maxLines: 2,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Reason for reassignment',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed:
              _submitting ||
                  _selectedVehicle == null ||
                  (widget.requiresReason && _reason.text.trim().length < 2)
              ? null
              : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Assign'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final rows = ref.read(adminEligibleVehiclesProvider(widget.booking.id));
    final options = rows.asData?.value ?? const <AdminAssignmentOption>[];
    final selected = options.where(
      (option) =>
          option.vehicleId == _selectedVehicle &&
          option.eligible &&
          option.driverId != null,
    );
    if (selected.isEmpty) return;
    setState(() => _submitting = true);
    try {
      await ref
          .read(adminRepositoryProvider)
          .assignBooking(
            bookingId: widget.booking.id,
            assignment: selected.first,
            reason: _reason.text.trim(),
          );
      ref.invalidate(adminBookingProvider(widget.booking.id));
      ref.invalidate(adminBookingsProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_errorMessage(error))));
      }
    }
  }
}

class _RescheduleDialog extends StatefulWidget {
  const _RescheduleDialog({required this.initial});

  final DateTime? initial;

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  final _reason = TextEditingController();
  DateTime? _scheduledFor;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reschedule booking'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedButton.icon(
            onPressed: _pickSchedule,
            icon: const Icon(Icons.calendar_month_outlined),
            label: Text(
              _scheduledFor == null
                  ? 'Choose date and time'
                  : _dateTime(_scheduledFor),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLength: 500,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Reason',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _scheduledFor == null || _reason.text.trim().length < 2
              ? null
              : () => Navigator.pop(context, (
                  scheduledFor: _scheduledFor!,
                  reason: _reason.text.trim(),
                )),
          child: const Text('Save schedule'),
        ),
      ],
    );
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final firstDate = DateTime(now.year, now.month, now.day);
    final initial = widget.initial != null && widget.initial!.isAfter(now)
        ? widget.initial!
        : now.add(const Duration(hours: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: DateTime(now.year + 2),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final value = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    if (value.isAfter(now)) setState(() => _scheduledFor = value);
  }
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.canRefund, required this.refundAmount});

  final bool canRefund;
  final int refundAmount;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();
  bool _refund = true;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Cancel booking'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('This action will be recorded in the audit history.'),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLength: 500,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Cancellation reason',
              border: OutlineInputBorder(),
            ),
          ),
          if (widget.canRefund)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _refund,
              onChanged: (value) => setState(() => _refund = value ?? false),
              title: Text('Refund ${_rupees(widget.refundAmount)}'),
              subtitle: const Text(
                'A refund failure will not undo the cancellation.',
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Keep booking'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: adminDanger),
          onPressed: _reason.text.trim().length < 2
              ? null
              : () => Navigator.pop(context, (
                  reason: _reason.text.trim(),
                  refund: widget.canRefund && _refund,
                )),
          child: const Text('Confirm cancellation'),
        ),
      ],
    );
  }
}

Widget _detailLine(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 92,
        child: Text(label, style: const TextStyle(color: adminMuted)),
      ),
      Expanded(
        child: Text(
          value,
          style: const TextStyle(color: adminInk, fontWeight: FontWeight.w500),
        ),
      ),
    ],
  ),
);

String _label(String value) => value
    .split(RegExp(r'[_\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _capacity(int litres) {
  if (litres < 1000) return '$litres KL';
  final kilolitres = litres / 1000;
  final value = kilolitres == kilolitres.roundToDouble()
      ? kilolitres.toInt().toString()
      : kilolitres.toString();
  return '$value KL';
}

String _dateTime(DateTime? value) => value == null
    ? 'Not available'
    : DateFormat('d MMM yyyy · h:mm a').format(value.toLocal());

String _rupees(int paise) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(paise / 100);

String _errorMessage(Object error) => error is AdminRequestFailure
    ? error.message
    : 'The action could not be completed. Refresh and try again.';
