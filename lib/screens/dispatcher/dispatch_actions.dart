import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/auth_feature_flags.dart';
import '../../app/providers.dart';
import '../../core/design_system/design_system.dart';
import '../../models/account.dart';
import '../../models/display_label.dart';
import '../../models/dispatcher.dart';
import '../../services/display_labels.dart';
import '../../services/record_details.dart';
import 'dispatch_assignment_screen.dart';

/// Actions for one dispatch order, in a sheet.
Future<void> showDispatchActions(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
) async {
  final dispatchOrder = DispatcherOrder.fromJson(order);
  final isDelayed =
      AuthFeatureFlags.newUiEnabled &&
      dispatchOrder.scheduledFor?.isBefore(DateTime.now()) == true &&
      !const {
        'delivered',
        'cancelled',
        'canceled',
        'rejected',
      }.contains(dispatchOrder.status.toLowerCase());
  final action = await showAppBottomSheet<String>(
    context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isDelayed)
            AppListRow(
              leading: const Icon(Icons.call_outlined),
              title: 'Call driver',
              onTap: () => Navigator.pop(sheetContext, 'call_driver'),
            ),
          if (isDelayed)
            AppListRow(
              leading: const Icon(Icons.notifications_active_outlined),
              title: 'Notify customer',
              onTap: () => Navigator.pop(sheetContext, 'notify_customer'),
            ),
          AppListRow(
            leading: const Icon(Icons.receipt_long_outlined),
            title: 'View order details',
            onTap: () => Navigator.pop(sheetContext, 'details'),
          ),
          AppListRow(
            leading: const Icon(Icons.assignment_ind_outlined),
            title: 'Assign vendor / fleet',
            onTap: () => Navigator.pop(sheetContext, 'assign'),
          ),
          AppListRow(
            leading: const Icon(Icons.sync_alt_outlined),
            title: 'Update status',
            onTap: () => Navigator.pop(sheetContext, 'status'),
          ),
          AppListRow(
            leading: const Icon(Icons.cancel_outlined),
            title: 'Cancel order',
            onTap: () => Navigator.pop(sheetContext, 'cancel'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted || action == null) return;
  switch (action) {
    case 'details':
      await showOrderDetails(context, ref, order);
    case 'assign':
      if (AuthFeatureFlags.newUiEnabled) {
        openDispatchAssignment(context, order);
      } else {
        await assignOrder(context, ref, order);
      }
    case 'status':
      await updateOrderStatus(context, ref, order);
    case 'cancel':
      await cancelOrder(context, ref, order);
    case 'call_driver':
      await callAssignedDriver(context, ref, order);
    case 'notify_customer':
      await notifyDelayedCustomer(context, ref, order);
  }
}

Future<void> callAssignedDriver(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
) async {
  try {
    final contact = await ref
        .read(appControllerProvider)
        .api
        .dispatcherDriverContact(order['id'].toString());
    final phone = contact['phone']?.toString().trim() ?? '';
    if (phone.isEmpty) {
      throw const FormatException('The assigned driver has no phone number.');
    }
    final launched = await launchUrl(
      Uri(scheme: 'tel', path: phone),
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw StateError('The phone dialer could not be opened.');
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(
        context,
        'Could not open the driver contact: $error',
        variant: AppSnackVariant.error,
      );
    }
  }
}

Future<void> notifyDelayedCustomer(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
) async {
  const message =
      'Your delivery is taking longer than expected. We are working to get an updated arrival time.';
  final confirmed = await showAppConfirmDialog(
    context,
    title: 'Notify customer?',
    message: message,
    confirmLabel: 'Send update',
  );
  if (!confirmed || !context.mounted) return;
  try {
    final notified = await ref
        .read(appControllerProvider)
        .api
        .dispatcherNotifyCustomer(
          orderId: order['id'].toString(),
          message: message,
        );
    if (!context.mounted) return;
    showAppSnack(
      context,
      notified
          ? 'Customer was notified.'
          : 'Customer notifications are disabled; no update was sent.',
      variant: notified ? AppSnackVariant.success : AppSnackVariant.error,
    );
  } catch (error) {
    if (context.mounted) {
      showAppSnack(
        context,
        'Could not notify the customer: $error',
        variant: AppSnackVariant.error,
      );
    }
  }
}

Future<void> showOrderDetails(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
) async {
  final detailsOrder = Map<String, dynamic>.from(order);
  final vendorId = order['vendor_id']?.toString();
  final vehicleId = order['vehicle_id']?.toString();
  final driverId = order['driver_id']?.toString();
  final needsVendorName =
      displayAssignedEntity(
        record: detailsOrder,
        idKey: 'vendor_id',
        labelKeys: const ['vendor_name', 'vendorName', 'vendor_business_name'],
        relatedKey: 'vendor',
        relatedLabelKeys: const ['business_name', 'businessName', 'name'],
      ) ==
      'Assigned';
  final needsVehicleNumber =
      displayAssignedEntity(
        record: detailsOrder,
        idKey: 'vehicle_id',
        labelKeys: const [
          'vehicle_number',
          'vehicleNumber',
          'registration_number',
          'registrationNumber',
        ],
        relatedKey: 'vehicle',
        relatedLabelKeys: const [
          'registration_number',
          'registrationNumber',
          'vehicle_number',
          'vehicleNumber',
        ],
      ) ==
      'Assigned';
  final needsDriverName =
      displayAssignedEntity(
        record: detailsOrder,
        idKey: 'driver_id',
        labelKeys: const ['driver_name', 'driverName'],
        relatedKey: 'driver',
        relatedLabelKeys: const ['full_name', 'fullName', 'name'],
      ) ==
      'Assigned';
  try {
    if (needsVendorName && vendorId != null && vendorId.isNotEmpty) {
      final vendors = await ref.read(dispatcherVendorsProvider.future);
      final vendor = vendors.where((item) => item.id == vendorId).firstOrNull;
      if (vendor != null) {
        final name = displayEntityLabel(
          vendor.data,
          idKeys: const ['id'],
          labelKeys: const [
            'business_name',
            'businessName',
            'vendor_name',
            'vendorName',
            'full_name',
            'fullName',
            'name',
          ],
          relatedKey: 'vendor',
          relatedLabelKeys: const ['business_name', 'name'],
        );
        if (name != null) detailsOrder['vendor_name'] = name;
      }
    }
    if (vendorId != null &&
        vendorId.isNotEmpty &&
        ((needsVehicleNumber && vehicleId != null && vehicleId.isNotEmpty) ||
            (needsDriverName && driverId != null && driverId.isNotEmpty))) {
      final vendor = await ref.read(
        dispatcherVendorDetailsProvider(vendorId).future,
      );
      final vehicles = vendor.data['vehicles'];
      if (needsVehicleNumber && vehicleId != null && vehicles is List) {
        final vehicle = vehicles
            .whereType<Map>()
            .where((item) => item['id']?.toString() == vehicleId)
            .firstOrNull;
        if (vehicle != null) detailsOrder['vehicle'] = vehicle;
      }
      final drivers = vendor.data['drivers'];
      if (needsDriverName && driverId != null && drivers is List) {
        final driver = drivers
            .whereType<Map>()
            .where((item) => item['id']?.toString() == driverId)
            .firstOrNull;
        if (driver != null) detailsOrder['driver'] = driver;
      }
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(
        context,
        'Could not load assignment names: ${error.toString()}',
        variant: AppSnackVariant.error,
      );
    }
  }
  if (!context.mounted) return;
  final status = detailsOrder['status']?.toString() ?? '';
  final details = <String, dynamic>{
    'Reference': detailsOrder['reference'] ?? 'Order',
    'Status': status.isEmpty ? '—' : StatusChip.statusLabel(status),
    'Service': displayServiceName(
      detailsOrder['service_name'] ??
          detailsOrder['serviceName'] ??
          detailsOrder['service'] ??
          detailsOrder['service_code'],
    ),
    'Location': displayLocationLabel(
      candidates: [detailsOrder['address_text'], detailsOrder['location']],
      hasCoordinates:
          detailsOrder['latitude'] != null && detailsOrder['longitude'] != null,
    ),
    'Amount':
        '₹${((detailsOrder['quoted_amount_paise'] as num?)?.toDouble() ?? 0) / 100}',
    'Schedule': detailsOrder['scheduled_for'] ?? '—',
    'Vendor': displayAssignedEntity(
      record: detailsOrder,
      idKey: 'vendor_id',
      labelKeys: const ['vendor_name', 'vendorName', 'vendor_business_name'],
      relatedKey: 'vendor',
      relatedLabelKeys: const ['business_name', 'businessName', 'name'],
    ),
    'Vehicle': displayAssignedEntity(
      record: detailsOrder,
      idKey: 'vehicle_id',
      labelKeys: const [
        'vehicle_number',
        'vehicleNumber',
        'registration_number',
        'registrationNumber',
      ],
      relatedKey: 'vehicle',
      relatedLabelKeys: const [
        'registration_number',
        'registrationNumber',
        'vehicle_number',
        'vehicleNumber',
      ],
    ),
    'Driver': displayAssignedEntity(
      record: detailsOrder,
      idKey: 'driver_id',
      labelKeys: const ['driver_name', 'driverName'],
      relatedKey: 'driver',
      relatedLabelKeys: const ['full_name', 'fullName', 'name'],
    ),
    if (isCancelledOrderStatus(detailsOrder['status']))
      'Cancellation reason':
          detailsOrder['cancellation_reason'] ??
          detailsOrder['cancellationReason'] ??
          'Not provided',
  };
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AppDialog(
      title: 'Dispatch order details',
      message: formatRecordDetails(details),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Assigns an approved vendor to the order, chosen in the vendor picker.
Future<void> assignOrder(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
) async {
  final vendors = await ref.read(dispatcherVendorsProvider.future);
  final eligible = vendors
      .where(
        (vendor) =>
            vendor.status == 'approved' ||
            vendor.data['verification'] == 'approved',
      )
      .toList();
  if (!context.mounted) return;
  if (eligible.isEmpty) {
    showAppSnack(
      context,
      'No approved vendors are available.',
      variant: AppSnackVariant.error,
    );
    return;
  }
  final vendorId = await pickVendor(context, eligible);
  if (vendorId == null || !context.mounted) return;
  try {
    await ref
        .read(appControllerProvider)
        .api
        .dispatcherAssignOrder(order['id'].toString(), vendorId: vendorId);
    ref.invalidate(dispatcherOrdersProvider);
    if (context.mounted) {
      showAppSnack(
        context,
        'Order assigned.',
        variant: AppSnackVariant.success,
      );
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(
        context,
        'Assignment failed: $error',
        variant: AppSnackVariant.error,
      );
    }
  }
}

/// Vendor picker sheet. Resolves to the chosen vendor id, or null.
Future<String?> pickVendor(BuildContext context, List<AccountRecord> vendors) {
  return showAppBottomSheet<String>(
    context,
    builder: (_) => _VendorPickerSheet(vendors: vendors),
  );
}

class _VendorPickerSheet extends StatefulWidget {
  const _VendorPickerSheet({required this.vendors});

  final List<AccountRecord> vendors;

  @override
  State<_VendorPickerSheet> createState() => _VendorPickerSheetState();
}

class _VendorPickerSheetState extends State<_VendorPickerSheet> {
  late String _selected = widget.vendors.first.id;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.xl,
        0,
        AppSpace.xl,
        AppSpace.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Assign vendor', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpace.md),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final vendor in widget.vendors)
                  AppListRow(
                    leading: Icon(
                      vendor.id == _selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: context.colors.primary,
                    ),
                    title: vendor.title,
                    onTap: () => setState(() => _selected = vendor.id),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Cancel',
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: PrimaryButton(
                  label: 'Assign',
                  onPressed: () => Navigator.pop(context, _selected),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<void> updateOrderStatus(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
) async {
  final allowed = DispatcherOrder.fromJson(order).allowedNextStatuses;
  if (allowed.isEmpty) {
    showAppSnack(
      context,
      'No status transitions are available for this order.',
      variant: AppSnackVariant.error,
    );
    return;
  }
  final value = await showAppBottomSheet<String>(
    context,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final status in allowed)
            AppListRow(
              leading: const Icon(Icons.sync_alt_outlined),
              title: StatusChip.statusLabel(status),
              onTap: () => Navigator.pop(sheetContext, status),
            ),
        ],
      ),
    ),
  );
  if (value == null || !context.mounted) return;
  try {
    await ref
        .read(appControllerProvider)
        .api
        .dispatcherUpdateStatus(order['id'].toString(), value);
    ref.invalidate(dispatcherOrdersProvider);
    if (context.mounted) {
      showAppSnack(
        context,
        'Order status updated.',
        variant: AppSnackVariant.success,
      );
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(
        context,
        'Status update failed: $error',
        variant: AppSnackVariant.error,
      );
    }
  }
}

/// Cancels an order. A reason is required; the sheet keeps the order if the
/// reason is left empty.
Future<void> cancelOrder(
  BuildContext context,
  WidgetRef ref,
  Map<String, dynamic> order,
) async {
  final reason = await showAppBottomSheet<String>(
    context,
    builder: (_) => const _CancelSheet(),
  );
  if (reason == null || reason.isEmpty || !context.mounted) return;
  try {
    await ref
        .read(appControllerProvider)
        .api
        .dispatcherCancelOrder(order['id'].toString(), reason);
    ref.invalidate(dispatcherOrdersProvider);
    if (context.mounted) {
      showAppSnack(
        context,
        'Order cancelled.',
        variant: AppSnackVariant.success,
      );
    }
  } catch (error) {
    if (context.mounted) {
      showAppSnack(
        context,
        'Cancellation failed: $error',
        variant: AppSnackVariant.error,
      );
    }
  }
}

class _CancelSheet extends StatefulWidget {
  const _CancelSheet();

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.xl,
        0,
        AppSpace.xl,
        AppSpace.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Cancel order', style: theme.textTheme.titleLarge),
          const SizedBox(height: AppSpace.lg),
          AppTextField(
            controller: _reason,
            label: 'Cancellation reason',
            minLines: 2,
            maxLines: 3,
          ),
          const SizedBox(height: AppSpace.xl),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'Keep',
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.danger.fg,
                    side: BorderSide(color: colors.danger.border),
                    minimumSize: const Size(64, AppSize.buttonHeight),
                  ),
                  onPressed: () => Navigator.pop(context, _reason.text.trim()),
                  child: const Text('Cancel order'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
