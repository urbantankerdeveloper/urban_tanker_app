import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/admin_management.dart';
import '../domain/admin_repository.dart';
import 'admin_components.dart';
import 'admin_partner_creation_dialog.dart';
import 'admin_repository_provider.dart';

class AdminPartnerDetailScreen extends ConsumerStatefulWidget {
  const AdminPartnerDetailScreen({
    required this.type,
    required this.id,
    super.key,
  });

  final String type;
  final String id;

  @override
  ConsumerState<AdminPartnerDetailScreen> createState() =>
      _AdminPartnerDetailScreenState();
}

class _AdminPartnerDetailScreenState
    extends ConsumerState<AdminPartnerDetailScreen> {
  bool _busy = false;

  AdminPartnerDetailQuery get _query => (type: widget.type, id: widget.id);

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(adminPartnerDetailProvider(_query));
    return Scaffold(
      backgroundColor: adminPage,
      appBar: AppBar(
        title: const Text('Partner details'),
        backgroundColor: adminPage,
        foregroundColor: adminInk,
        actions: [
          IconButton(
            onPressed: () => ref.invalidate(adminPartnerDetailProvider(_query)),
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: AdminAsyncBody(
        value: detail,
        onRetry: () => ref.invalidate(adminPartnerDetailProvider(_query)),
        builder: _content,
      ),
    );
  }

  Widget _content(AdminRecord detail) {
    final isApplication = widget.type == 'application';
    final isDriver = widget.type == 'driver';
    final isVehicle = widget.type == 'vehicle';
    final vehicles = _recordList(detail['vehicles']);
    final drivers = _recordList(detail['drivers']);
    final documents = ref.watch(adminPartnerDocumentsProvider(_query));
    final history = isApplication
        ? ref.watch(adminPartnerHistoryProvider(widget.id))
        : null;
    final title = _text(
      detail,
      'business_name',
      _text(detail, 'name', _text(detail, 'registration_number', 'Partner')),
    );
    final status = _text(detail, 'status', _text(detail, 'verification'));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        AdminPageHeader(
          title: title,
          subtitle: '${_label(widget.type)} · ${_label(status)}',
        ),
        if (isDriver) ...[
          const SizedBox(height: 8),
          Center(child: _driverPhoto(detail)),
        ],
        const SizedBox(height: 12),
        AdminContentCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isApplication)
                _line('Reference', _text(detail, 'reference'))
              else if (widget.type == 'vendor')
                _line(
                  'Vehicles · Drivers',
                  '${vehicles.length} · ${drivers.length}',
                ),
              if (isDriver)
                _line('Mobile', _text(detail, 'mobile_masked', 'Not provided'))
              else
                _line('Mobile', _text(detail, 'phone_masked', 'Not provided')),
              if (detail['whatsapp_masked'] != null)
                _line('WhatsApp', _text(detail, 'whatsapp_masked')),
              if (detail['email'] != null)
                _line('Email', _text(detail, 'email')),
              if (widget.type == 'vendor' || isApplication)
                _line('Service area', _text(detail, 'service_zone')),
              if (isApplication) ...[
                _line('Partner type', _label(_text(detail, 'partner_type'))),
                _line('Address', _text(detail, 'business_address')),
                _line('Services', _stringList(detail['service_codes'])),
                _line('Vehicles requested', _text(detail, 'vehicle_count')),
                _line(
                  'Primary registration',
                  _text(detail, 'primary_registration'),
                ),
                _line('Capacity', _text(detail, 'vehicle_capacity')),
                _line('Availability', _text(detail, 'availability')),
                if (_text(detail, 'notes').isNotEmpty)
                  _line('Notes', _text(detail, 'notes')),
                if (_text(detail, 'review_note').isNotEmpty)
                  _line('Review note', _text(detail, 'review_note')),
              ] else if (widget.type == 'vendor') ...[
                _line('Verification', _label(status)),
                _line('Online', detail['is_online'] == true ? 'Yes' : 'No'),
                for (final vehicle in vehicles)
                  _line(
                    'Vehicle',
                    '${_text(vehicle, 'registration_number')} · ${_capacity(vehicle['capacity_litres'])} · ${_label(_text(vehicle, 'verification'))}',
                  ),
                for (final driver in drivers)
                  _line(
                    'Driver',
                    '${_text(driver, 'name')} · ${_text(driver, 'mobile_masked', 'Mobile hidden')} · ${_label(_text(driver, 'verification'))}',
                  ),
              ] else if (isDriver) ...[
                _line(
                  'Driving licence number',
                  _text(detail, 'licence_number'),
                ),
                _line('Online', detail['is_online'] == true ? 'Yes' : 'No'),
                _line('Verification', _label(status)),
                _line('Vendor', _vendorName(detail['vendors'])),
              ] else if (isVehicle) ...[
                _line('Capacity', _capacity(detail['capacity_litres'])),
                _line('Verification', _label(status)),
                _line('Vendor', _vendorName(detail['vendors'])),
              ],
            ],
          ),
        ),
        if (isDriver || isVehicle) ...[
          const SizedBox(height: 12),
          adminActionButton(
            label: 'Update required documents',
            outlined: true,
            onPressed: _busy ? null : _updatePartnerDocuments,
          ),
        ],
        const SizedBox(height: 14),
        const AdminSectionTitle('Documents'),
        AdminContentCard(
          child: AdminAsyncBody(
            value: documents,
            onRetry: () =>
                ref.invalidate(adminPartnerDocumentsProvider(_query)),
            builder: (rows) => rows.isEmpty
                ? const AdminEmptyState(
                    title: 'No documents found',
                    detail:
                        'Documents will appear after the partner uploads them.',
                  )
                : Column(
                    children: [
                      for (final document in rows) _documentCard(document),
                    ],
                  ),
          ),
        ),
        if (history != null) ...[
          const SizedBox(height: 14),
          const AdminSectionTitle('Review history'),
          AdminContentCard(
            child: AdminAsyncBody(
              value: history,
              onRetry: () =>
                  ref.invalidate(adminPartnerHistoryProvider(widget.id)),
              builder: (rows) => rows.isEmpty
                  ? const AdminEmptyState(
                      title: 'No review history',
                      detail: 'Partner review activity will appear here.',
                    )
                  : Column(
                      children: [
                        for (final row in rows)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${_label(_text(row, 'old_status', 'New'))} → ${_label(_text(row, 'new_status'))}',
                            ),
                            subtitle: Text(
                              [
                                _text(row, 'actor_type'),
                                _text(row, 'review_note'),
                                _dateTime(row['created_at']),
                              ].where((value) => value.isNotEmpty).join(' · '),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ],
        if (isApplication &&
            const {
              'submitted',
              'under_review',
              'additional_info_required',
            }.contains(status)) ...[
          const SizedBox(height: 14),
          const AdminSectionTitle('Review'),
          Row(
            children: [
              Expanded(
                child: adminActionButton(
                  label: 'Reject',
                  destructive: true,
                  outlined: true,
                  onPressed: _busy ? null : () => _setPartnerStatus('rejected'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: adminActionButton(
                  label: isApplication ? 'Approve' : 'Suspend',
                  onPressed: _busy
                      ? null
                      : () => _setPartnerStatus(
                          isApplication ? 'approved' : 'suspended',
                        ),
                ),
              ),
            ],
          ),
        ] else if (!isApplication && status == 'approved') ...[
          const SizedBox(height: 14),
          adminActionButton(
            label: 'Suspend partner',
            destructive: true,
            outlined: true,
            onPressed: _busy ? null : () => _setPartnerStatus('suspended'),
          ),
        ] else if (!isApplication && status == 'suspended') ...[
          const SizedBox(height: 14),
          adminActionButton(
            label: 'Reactivate partner',
            onPressed: _busy ? null : () => _setPartnerStatus('approved'),
          ),
        ] else if (!isApplication && status == 'pending') ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: adminActionButton(
                  label: 'Reject',
                  destructive: true,
                  outlined: true,
                  onPressed: _busy ? null : () => _setPartnerStatus('rejected'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: adminActionButton(
                  label: 'Approve',
                  onPressed: _busy ? null : () => _setPartnerStatus('approved'),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _documentCard(AdminRecord document) {
    final title = _text(
      document,
      'documentType',
      _text(document, 'name', 'Document'),
    );
    final verification = _text(document, 'verification', 'pending');
    final expiry = DateTime.tryParse(_text(document, 'expiresOn'));
    final daysLeft = expiry?.difference(DateTime.now()).inDays;
    final expiryLabel = expiry == null
        ? 'No expiry date'
        : daysLeft! < 0
        ? 'Expired'
        : daysLeft <= 30
        ? 'Expires in $daysLeft days'
        : 'Valid until ${DateFormat('d MMM yyyy').format(expiry)}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.description_outlined, color: adminPrimary),
      title: Text(title),
      subtitle: Text(
        '${_label(verification)} · $expiryLabel · Tap to view',
        style: TextStyle(
          color: daysLeft != null && daysLeft <= 30 ? adminDanger : adminMuted,
        ),
      ),
      trailing: verification == 'pending' || verification == 'submitted'
          ? PopupMenuButton<String>(
              tooltip: 'Review document',
              onSelected: (value) => _reviewDocument(document, value),
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'approved', child: Text('Verify')),
                PopupMenuItem(value: 'rejected', child: Text('Reject')),
              ],
            )
          : const Icon(Icons.open_in_new, color: adminMuted),
      onTap: () => _openDocument(document),
    );
  }

  Future<void> _openDocument(AdminRecord document) async {
    final url = _text(document, 'downloadUrl');
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      _message('A valid document link was not provided.');
      return;
    }
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        _message('The document could not be opened. Request a new link.');
      }
    } catch (error) {
      _message('The document could not be opened: $error');
    }
  }

  Future<void> _reviewDocument(AdminRecord document, String status) async {
    final reason = status == 'rejected'
        ? await _reasonDialog('Document rejection reason')
        : null;
    if (status == 'rejected' && (reason == null || reason.length < 2)) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(adminManagementRepositoryProvider)
          .updateDocumentStatus(
            id: _text(document, 'id'),
            verification: status,
            reason: reason,
          );
      ref.invalidate(adminPartnerDocumentsProvider(_query));
      _message('Document status updated.');
    } catch (error) {
      _message(_failureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _updatePartnerDocuments() async {
    final documents = await showDialog<Map<String, AdminPartnerUploadFile>>(
      context: context,
      builder: (context) =>
          AdminPartnerDocumentsUpdateDialog(type: widget.type),
    );
    if (documents == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(adminManagementRepositoryProvider)
          .updatePartnerDocuments(
            type: widget.type,
            id: widget.id,
            documents: documents,
          );
      ref.invalidate(adminPartnerDocumentsProvider(_query));
      _message('New documents uploaded and marked pending review.');
    } catch (error) {
      _message(_failureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _setPartnerStatus(String status) async {
    final reason = status == 'rejected' || status == 'suspended'
        ? await _reasonDialog(
            status == 'rejected' ? 'Rejection reason' : 'Suspension reason',
          )
        : null;
    if ((status == 'rejected' || status == 'suspended') &&
        (reason == null || reason.length < 2)) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.type == 'application') {
        await ref
            .read(adminManagementRepositoryProvider)
            .reviewPartnerApplication(
              widget.id,
              status: status,
              reviewNote: reason,
            );
      } else {
        await ref
            .read(adminManagementRepositoryProvider)
            .updatePartnerStatus(
              type: switch (widget.type) {
                'driver' => 'drivers',
                'vehicle' => 'vehicles',
                _ => 'vendors',
              },
              id: widget.id,
              status: status,
              reason: reason,
            );
      }
      ref.invalidate(adminPartnerDetailProvider(_query));
      ref.invalidate(
        adminPartnerRowsProvider(switch (widget.type) {
          'application' => 'pending',
          'driver' => 'drivers',
          'vehicle' => 'vehicles',
          _ => 'vendors',
        }),
      );
      _message('Partner status updated.');
    } catch (error) {
      _message(_failureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _reasonDialog(String title) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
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
    return result;
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

String _vendorName(Object? value) {
  if (value is Map) return value['business_name']?.toString() ?? 'Not assigned';
  return 'Not assigned';
}

Widget _driverPhoto(AdminRecord driver) {
  final uri = Uri.tryParse(_text(driver, 'profile_photo_url'));
  if (uri == null || uri.scheme != 'https') {
    return const CircleAvatar(
      radius: 34,
      child: Icon(Icons.person_outline, size: 32),
    );
  }
  return ClipOval(
    child: Image.network(
      uri.toString(),
      width: 68,
      height: 68,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const CircleAvatar(
        radius: 34,
        child: Icon(Icons.person_outline, size: 32),
      ),
    ),
  );
}

List<AdminRecord> _recordList(Object? value) =>
    value is List ? value.map(adminRecordMap).toList() : const [];

Widget _line(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 4),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 120,
        child: Text(label, style: const TextStyle(color: adminMuted)),
      ),
      Expanded(
        child: Text(
          value.isEmpty ? 'Not available' : value,
          style: const TextStyle(color: adminInk),
        ),
      ),
    ],
  ),
);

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

String _stringList(Object? value) =>
    value is List ? value.map((item) => item.toString()).join(', ') : '';

String _capacity(Object? value) {
  final litres = value is num ? value.toInt() : 0;
  if (litres <= 0) return 'Capacity not set';
  final capacity = litres >= 1000 ? litres / 1000 : litres.toDouble();
  return '${capacity == capacity.roundToDouble() ? capacity.toInt() : capacity} KL';
}

String _dateTime(Object? value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null
      ? ''
      : DateFormat('d MMM yyyy · h:mm a').format(date.toLocal());
}

String _failureMessage(Object error) => error is AdminRequestFailure
    ? error.message
    : 'The partner update could not be completed. Try again.';
