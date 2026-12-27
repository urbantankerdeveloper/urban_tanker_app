import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_management.dart';
import '../domain/admin_repository.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminPartnersScreen extends ConsumerStatefulWidget {
  const AdminPartnersScreen({super.key});

  @override
  ConsumerState<AdminPartnersScreen> createState() =>
      _AdminPartnersScreenState();
}

class _AdminPartnersScreenState extends ConsumerState<AdminPartnersScreen> {
  static const _tabs = [
    ('Pending', 'pending'),
    ('Vendors', 'vendors'),
    ('Drivers', 'drivers'),
    ('Vehicles', 'vehicles'),
  ];

  String _type = 'pending';
  String? _busyId;

  @override
  Widget build(BuildContext context) {
    final partners = ref.watch(adminPartnerRowsProvider(_type));
    return Column(
      children: [
        const AdminPageHeader(
          title: 'Partners',
          subtitle: 'Approvals and accounts',
        ),
        SizedBox(
          height: 58,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: [
              for (final tab in _tabs)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: AdminFilterChip(
                    label: tab.$1,
                    selected: tab.$2 == _type,
                    onTap: () => setState(() => _type = tab.$2),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async =>
                ref.invalidate(adminPartnerRowsProvider(_type)),
            child: AdminAsyncBody(
              value: partners,
              onRetry: () => ref.invalidate(adminPartnerRowsProvider(_type)),
              builder: (rows) => rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: [
                        const AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No partners found',
                            detail: 'There are no records in this category.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
                      itemCount: rows.length,
                      itemBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _partnerCard(rows[index]),
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _partnerCard(AdminRecord record) {
    final id = _text(record, 'id');
    final title = switch (_type) {
      'pending' || 'vendors' => _text(record, 'business_name', 'Partner'),
      'drivers' => _text(record, 'name', 'Driver'),
      _ => _text(record, 'registration_number', 'Vehicle'),
    };
    final status = _text(
      record,
      _type == 'pending' ? 'status' : 'verification',
      'unknown',
    );
    final detail = switch (_type) {
      'pending' =>
        '${_label(_text(record, 'partner_type', 'Vendor'))} · ${_text(record, 'vehicle_count', '0')} vehicles · ${_text(record, 'phone_masked', 'Mobile not provided')}',
      'vendors' =>
        '${_text(record, 'service_zone', 'Service zone not set')} · ${_text(record, 'phone_masked', 'Mobile not provided')}',
      'drivers' =>
        'Driver · ${_text(record, 'mobile_masked', 'Mobile not provided')}',
      _ => '${_capacity(record['capacity_litres'])} · ${_label(status)}',
    };
    final canOpen = _type == 'pending' || _type == 'vendors';
    return AdminContentCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: canOpen
            ? () => context.push(
                '/admin/partners/${_type == 'pending' ? 'application' : 'vendor'}/$id',
              )
            : null,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: adminInk,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_type != 'pending')
                    Text(
                      _label(status),
                      style: TextStyle(
                        color: status == 'approved'
                            ? adminSuccess
                            : adminWarning,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (canOpen)
                    const Padding(
                      padding: EdgeInsets.only(left: 6),
                      child: Icon(Icons.chevron_right, color: adminMuted),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(detail, style: const TextStyle(color: adminMuted)),
              if (_type == 'pending' || status == 'pending') ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: adminActionButton(
                        label: 'Approve',
                        onPressed: _busyId == id
                            ? null
                            : () => _changeStatus(record, 'approved'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: adminActionButton(
                        label: 'Reject',
                        outlined: true,
                        onPressed: _busyId == id
                            ? null
                            : () => _changeStatus(record, 'rejected'),
                      ),
                    ),
                  ],
                ),
              ] else if (status == 'approved' && _type != 'pending') ...[
                const SizedBox(height: 8),
                adminActionButton(
                  label: 'Suspend',
                  destructive: true,
                  outlined: true,
                  onPressed: _busyId == id
                      ? null
                      : () => _changeStatus(record, 'suspended'),
                ),
              ] else if (status == 'suspended' && _type != 'pending') ...[
                const SizedBox(height: 8),
                adminActionButton(
                  label: 'Reactivate',
                  outlined: true,
                  onPressed: _busyId == id
                      ? null
                      : () => _changeStatus(record, 'approved'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _changeStatus(AdminRecord record, String status) async {
    final id = _text(record, 'id');
    final requiresReason = status == 'rejected' || status == 'suspended';
    final reason = requiresReason
        ? await _reasonDialog(
            status == 'rejected' ? 'Rejection reason' : 'Suspension reason',
          )
        : null;
    if (requiresReason && (reason == null || reason.trim().length < 2)) return;
    setState(() => _busyId = id);
    try {
      if (_type == 'pending') {
        await ref
            .read(adminManagementRepositoryProvider)
            .reviewPartnerApplication(id, status: status, reviewNote: reason);
      } else {
        await ref
            .read(adminManagementRepositoryProvider)
            .updatePartnerStatus(
              type: _type,
              id: id,
              status: status,
              reason: reason,
            );
      }
      ref.invalidate(adminPartnerRowsProvider(_type));
      _message('Partner status updated.');
    } catch (error) {
      _message(_failureMessage(error));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<String?> _reasonDialog(String title) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Required',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().length >= 2) {
                Navigator.pop(context, controller.text.trim());
              }
            },
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return reason;
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(value)));
  }
}

String _text(AdminRecord record, String key, [String fallback = '']) {
  final value = record[key];
  return value == null || value.toString().isEmpty
      ? fallback
      : value.toString();
}

String _label(String value) => value
    .split(RegExp(r'[_\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _capacity(Object? value) {
  final litres = value is num ? value.toInt() : 0;
  if (litres <= 0) return 'Capacity not set';
  final capacity = litres >= 1000 ? litres / 1000 : litres.toDouble();
  return '${capacity == capacity.roundToDouble() ? capacity.toInt() : capacity} KL';
}

String _failureMessage(Object error) => error is AdminRequestFailure
    ? error.message
    : 'The partner update could not be completed. Try again.';
