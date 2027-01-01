import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_management.dart';
import '../domain/admin_repository.dart';
import 'admin_components.dart';
import 'admin_partner_creation_dialog.dart';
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
  bool _creating = false;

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
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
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
              PopupMenuButton<String>(
                tooltip: 'Add partner',
                enabled: !_creating,
                icon: const Icon(Icons.add_circle_outline, color: adminPrimary),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'vendors', child: Text('Add vendor')),
                  PopupMenuItem(value: 'drivers', child: Text('Add driver')),
                  PopupMenuItem(value: 'vehicles', child: Text('Add vehicle')),
                ],
                onSelected: _addPartner,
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
        'Driver · ${_text(record, 'mobile_masked', 'Mobile not provided')} · ${_vendorLabel(record)}',
      _ =>
        '${_capacity(record['capacity_litres'])} · ${_label(status)} · ${_vendorLabel(record)}',
    };
    return AdminContentCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: () => context.push(
          '/admin/partners/${switch (_type) {
            'pending' => 'application',
            'vendors' => 'vendor',
            'drivers' => 'driver',
            _ => 'vehicle',
          }}/$id',
        ),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_type == 'drivers') ...[
                    _driverAvatar(record),
                    const SizedBox(width: 10),
                  ],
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
              if (_type == 'drivers' || _type == 'vehicles') ...[
                const SizedBox(height: 8),
                adminActionButton(
                  label: _text(record, 'vendor_id').isEmpty
                      ? 'Assign vendor'
                      : 'Change vendor',
                  outlined: true,
                  onPressed: _busyId == id
                      ? null
                      : () => _changeAssetVendor(record),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _driverAvatar(AdminRecord record) {
    final url = Uri.tryParse(_text(record, 'profile_photo_url'));
    if (url == null || url.scheme != 'https') {
      return const CircleAvatar(radius: 22, child: Icon(Icons.person_outline));
    }
    return ClipOval(
      child: Image.network(
        url.toString(),
        width: 44,
        height: 44,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) =>
            const CircleAvatar(radius: 22, child: Icon(Icons.person_outline)),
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

  Future<void> _addPartner(String type) async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final repository = ref.read(adminManagementRepositoryProvider);
      var vendors = const <AdminRecord>[];
      String? vendorLoadError;
      if (type != 'vendors') {
        try {
          vendors = await repository.getPartnerRows('vendors');
        } catch (error) {
          vendorLoadError = _failureMessage(error);
        }
      }
      if (!mounted) return;

      final creation = await showDialog<AdminPartnerCreation>(
        context: context,
        builder: (context) => AdminPartnerCreationDialog(
          type: type,
          vendors: vendors,
          vendorLoadError: vendorLoadError,
        ),
      );
      if (creation == null || !mounted) return;

      if (creation is AdminVendorCreation) {
        await repository.createVendor(
          name: creation.name,
          email: creation.email,
          password: creation.password,
          phone: creation.phone,
          businessName: creation.businessName,
          serviceZone: creation.serviceZone,
        );
      } else if (creation is AdminDriverCreation) {
        await repository.createDriver(
          vendorId: creation.vendorId,
          name: creation.name,
          mobileE164: creation.mobileE164,
          licenceNumber: creation.licenceNumber,
          profilePhoto: creation.profilePhoto,
          aadhaarCard: creation.aadhaarCard,
          drivingLicence: creation.drivingLicence,
        );
      } else if (creation is AdminVehicleCreation) {
        await repository.createVehicle(
          vendorId: creation.vendorId,
          registrationNumber: creation.registrationNumber,
          capacityLitres: creation.capacityLitres,
          registrationCertificate: creation.registrationCertificate,
          insuranceCopy: creation.insuranceCopy,
        );
      }

      ref.invalidate(adminPartnerRowsProvider(type));
      _message('${_singular(type)} created and marked pending approval.');
    } catch (error) {
      _message(_failureMessage(error));
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _changeAssetVendor(AdminRecord record) async {
    final type = _type;
    final id = _text(record, 'id');
    final currentVendorId = _text(record, 'vendor_id');
    final normalizedVendorId = currentVendorId.isEmpty ? null : currentVendorId;
    if (type != 'drivers' && type != 'vehicles') return;
    setState(() => _busyId = id);
    try {
      final repository = ref.read(adminManagementRepositoryProvider);
      final vendors = await repository.getPartnerRows('vendors');
      if (!mounted) return;
      if (vendors.isEmpty && normalizedVendorId == null) {
        _message('Create a vendor before assigning this asset.');
        return;
      }

      final choice = await showDialog<AdminPartnerVendorChoice>(
        context: context,
        builder: (context) => AdminPartnerVendorDialog(
          vendors: vendors,
          currentVendorId: normalizedVendorId,
          allowUnassigned: type != 'drivers' || record['has_account'] != true,
        ),
      );
      if (choice == null || choice.vendorId == normalizedVendorId || !mounted) {
        return;
      }

      await repository.updatePartnerVendor(
        type: type,
        id: id,
        vendorId: choice.vendorId,
      );
      ref.invalidate(adminPartnerRowsProvider(type));
      _message(
        choice.vendorId == null
            ? '${_singular(type)} is now unassigned.'
            : '${_singular(type)} linked to vendor.',
      );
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

String _singular(String type) => switch (type) {
  'vendors' => 'vendor',
  'drivers' => 'driver',
  'vehicles' => 'vehicle',
  _ => type,
};

String _vendorLabel(AdminRecord record) {
  final vendor = record['vendors'];
  if (vendor is Map && vendor['business_name'] is String) {
    return vendor['business_name'] as String;
  }
  return _text(record, 'vendor_id').isEmpty ? 'Unassigned' : 'Vendor assigned';
}

String _capacity(Object? value) {
  final litres = value is num ? value.toInt() : 0;
  if (litres <= 0) return 'Capacity not set';
  final capacity = litres >= 1000 ? litres / 1000 : litres.toDouble();
  return '${capacity == capacity.roundToDouble() ? capacity.toInt() : capacity} KL';
}

String _failureMessage(Object error) => error is AdminRequestFailure
    ? error.message
    : 'The partner update could not be completed. Try again.';
