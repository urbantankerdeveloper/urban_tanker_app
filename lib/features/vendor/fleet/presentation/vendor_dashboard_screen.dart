import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../../core/config/app_config.dart';
import '../../../../core/storage/session_token_store.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../data/api_vendor_repository.dart';
import '../domain/vendor_dashboard.dart';
import 'vendor_repository_provider.dart';

class VendorDashboardScreen extends ConsumerStatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  ConsumerState<VendorDashboardScreen> createState() =>
      _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends ConsumerState<VendorDashboardScreen> {
  int _tab = 0;
  int _orderLifecycleTab = 0;
  String? _actionError;
  bool _saving = false;
  io.Socket? _socket;

  @override
  void initState() {
    super.initState();
    unawaited(_connectVendorEvents());
  }

  @override
  void dispose() {
    _socket
      ?..disconnect()
      ..dispose();
    super.dispose();
  }

  Future<void> _connectVendorEvents() async {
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
      ..onConnect((_) => ref.invalidate(vendorDashboardProvider))
      ..on(
        'vendor.order.created',
        (_) => ref.invalidate(vendorDashboardProvider),
      )
      ..on('vendor.order.taken', (_) => ref.invalidate(vendorDashboardProvider))
      ..on(
        'vendor.order.declined',
        (_) => ref.invalidate(vendorDashboardProvider),
      )
      ..on('booking.updated', (_) => ref.invalidate(vendorDashboardProvider))
      ..on(
        'driver.access_issue.created',
        (_) => ref.invalidate(vendorDashboardProvider),
      )
      ..on(
        'multi_service.offer.created',
        (_) => ref.invalidate(vendorDashboardProvider),
      )
      ..on(
        'multi_service.offer.taken',
        (_) => ref.invalidate(vendorDashboardProvider),
      )
      ..onConnectError((_) {
        debugPrint('Vendor realtime connection failed.');
      })
      ..connect();
  }

  Future<void> _signOut() async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) context.go('/auth/customer');
    } on PlatformException {
      if (mounted) {
        setState(
          () => _actionError = 'Saved credentials could not be cleared.',
        );
      }
    }
  }

  Future<void> _runAction(Future<void> Function() action) async {
    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      await action();
      if (mounted) ref.invalidate(vendorDashboardProvider);
    } on VendorRequestException catch (error) {
      if (mounted) setState(() => _actionError = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _actionError = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _assignOrder(
    VendorDashboard dashboard,
    VendorOrder order,
  ) async {
    final approvedVehicles = dashboard.vehicles
        .where(
          (vehicle) => vehicle.isActive && vehicle.verification == 'approved',
        )
        .toList(growable: false);
    final approvedDrivers = dashboard.drivers
        .where((driver) => driver.isActive && driver.verification == 'approved')
        .toList(growable: false);
    if (approvedVehicles.isEmpty || approvedDrivers.isEmpty) {
      setState(() {
        _actionError = 'Add an active, approved vehicle and driver before accepting an order.';
      });
      return;
    }
    final assignment = await showModalBottomSheet<_Assignment>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _AssignOrderSheet(
        vehicles: approvedVehicles,
        drivers: approvedDrivers,
      ),
    );
    if (assignment == null) return;
    await _runAction(
      () => ref
          .read(vendorRepositoryProvider)
          .acceptOrder(
            orderId: order.id,
            vehicleId: assignment.vehicleId,
            driverId: assignment.driverId,
          ),
    );
  }

  Future<void> _rejectOrder(VendorOrder order) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => const _RejectOrderSheet(),
    );
    if (reason == null) return;
    await _runAction(
      () => ref
          .read(vendorRepositoryProvider)
          .rejectOrder(orderId: order.id, reason: reason),
    );
  }

  Future<void> _advanceOrder(VendorOrder order) async {
    if (order.status == 'Accepted') {
      await _runAction(
        () => ref
            .read(vendorRepositoryProvider)
            .updateOrderStatus(orderId: order.id, status: 'en_route'),
      );
      return;
    }
    if (order.status == 'En route') {
      await _runAction(
        () => ref
            .read(vendorRepositoryProvider)
            .updateOrderStatus(orderId: order.id, status: 'arrived'),
      );
      return;
    }
    if (order.status == 'Arrived') {
      final otp = await showDialog<String>(
        context: context,
        builder: (context) => const _DeliveryOtpDialog(),
      );
      if (otp == null) return;
      await _runAction(
        () => ref
            .read(vendorRepositoryProvider)
            .verifyDelivery(orderId: order.id, otp: otp),
      );
    }
  }

  Future<void> _addVehicle() async {
    final input = await showDialog<_VehicleInput>(
      context: context,
      builder: (context) => const _AddVehicleDialog(),
    );
    if (input == null) return;
    await _runAction(
      () => ref
          .read(vendorRepositoryProvider)
          .addVehicle(
            registrationNumber: input.registration,
            capacityLitres: input.capacity,
          ),
    );
  }

  Future<void> _addDriver() async {
    final input = await showDialog<_DriverInput>(
      context: context,
      builder: (context) => const _AddDriverDialog(),
    );
    if (input == null) return;
    await _runAction(
      () => ref
          .read(vendorRepositoryProvider)
          .addDriver(
            name: input.name,
            mobile: input.mobile,
            licenceNumber: input.licence,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(vendorDashboardProvider);
    final session = ref.watch(authControllerProvider).asData?.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Vendor fleet'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => context.push<void>('/vendor/notifications'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          IconButton(
            tooltip: 'Edit profile',
            onPressed: () => context.push<void>('/profile'),
            icon: ProfileAvatar(
              name: session?.name ?? '',
              imageUrl: session?.avatarUrl,
              radius: 18,
              backgroundColor: AppColors.teal50,
              foregroundColor: AppColors.aqua,
            ),
          ),
          IconButton(
            tooltip: 'Sign out',
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: dashboard.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stackTrace) => _DashboardError(
          message: error is VendorRequestException
              ? error.message
              : 'Vendor dashboard could not be loaded.',
          onRetry: () => ref.invalidate(vendorDashboardProvider),
        ),
        data: (data) => _buildTab(context, data),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Fleet',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_shipping_outlined),
            label: 'Vehicles',
          ),
          NavigationDestination(
            icon: Icon(Icons.groups_outlined),
            label: 'Drivers',
          ),
        ],
        onDestinationSelected: (index) => setState(() {
          _tab = index;
          _actionError = null;
        }),
      ),
    );
  }

  Widget _buildTab(BuildContext context, VendorDashboard data) {
    final content = switch (_tab) {
      1 => _ordersTab(data),
      2 => _vehiclesTab(data),
      3 => _driversTab(data),
      _ => _fleetTab(data),
    };
    return RefreshIndicator(
      onRefresh: () => ref.refresh(vendorDashboardProvider.future),
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(18),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (_actionError != null) ...[
                  _InlineError(message: _actionError!),
                  const SizedBox(height: 12),
                ],
                if (_saving) const LinearProgressIndicator(),
                content,
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fleetTab(VendorDashboard data) {
    final available = data.orders
        .where((order) => order.status == 'Available')
        .length;
    final activeVehicles = data.vehicles
        .where(
          (vehicle) => vehicle.isActive && vehicle.verification == 'approved',
        )
        .length;
    final activeDrivers = data.drivers
        .where((driver) => driver.isActive && driver.verification == 'approved')
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Fleet overview',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                title: 'New orders',
                value: '$available',
                icon: Icons.notifications_active_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                title: 'Vehicles',
                value: '$activeVehicles / ${data.vehicles.length}',
                icon: Icons.local_shipping_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                title: 'Drivers',
                value: '$activeDrivers / ${data.drivers.length}',
                icon: Icons.person_outline,
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        _sectionHeader('Latest orders', onTap: () => setState(() => _tab = 1)),
        if (data.orders.isEmpty)
          const _EmptyState(
            title: 'No orders yet',
            subtitle: 'New delivery requests will appear here.',
          )
        else
          ...data.orders.take(5).map((order) => _orderCard(data, order)),
      ],
    );
  }

  Widget _ordersTab(VendorDashboard data) {
    const lifecycleTabs = ['Offers', 'In progress', 'Completed', 'Closed'];
    final counts = [
      data.orders
          .where((order) => {'Available', 'Assigned'}.contains(order.status))
          .length,
      data.orders
          .where(
            (order) =>
                {'Accepted', 'En route', 'Arrived'}.contains(order.status),
          )
          .length,
      data.orders.where((order) => order.status == 'Delivered').length,
      data.orders
          .where((order) => {'Rejected', 'Unavailable'}.contains(order.status))
          .length,
    ];
    final lifecycleOrders = data.orders
        .where((order) {
          return switch (_orderLifecycleTab) {
            0 => {'Available', 'Assigned'}.contains(order.status),
            1 => {'Accepted', 'En route', 'Arrived'}.contains(order.status),
            2 => order.status == 'Delivered',
            _ => {'Rejected', 'Unavailable'}.contains(order.status),
          };
        })
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Orders', onTap: () {}),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (var index = 0; index < lifecycleTabs.length; index++)
              ChoiceChip(
                label: Text('${lifecycleTabs[index]} (${counts[index]})'),
                selected: _orderLifecycleTab == index,
                onSelected: (selected) {
                  if (selected) setState(() => _orderLifecycleTab = index);
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (data.orders.isEmpty)
          const _EmptyState(
            title: 'No orders yet',
            subtitle: 'New delivery requests will appear here.',
          )
        else if (lifecycleOrders.isEmpty)
          _EmptyState(
            title:
                'No ${lifecycleTabs[_orderLifecycleTab].toLowerCase()} orders',
            subtitle: _orderLifecycleTab == 0
                ? 'New delivery offers will appear here.'
                : 'Orders will appear here as their status changes.',
          )
        else
          ...lifecycleOrders.map((order) => _orderCard(data, order)),
      ],
    );
  }

  Widget _vehiclesTab(VendorDashboard data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(
          'Vehicles',
          actionLabel: 'Add vehicle',
          onTap: _addVehicle,
        ),
        if (data.vehicles.isEmpty)
          const _EmptyState(
            title: 'No vehicles added',
            subtitle: 'Add a vehicle to accept matching delivery requests.',
          )
        else
          ...data.vehicles.map(
            (vehicle) => _FleetListTile(
              icon: Icons.local_shipping_outlined,
              title: vehicle.registrationNumber,
              subtitle: '${vehicle.capacityLitres} L',
              status: vehicle.verification,
              isActive: vehicle.isActive,
            ),
          ),
      ],
    );
  }

  Widget _driversTab(VendorDashboard data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader('Drivers', actionLabel: 'Add driver', onTap: _addDriver),
        if (data.drivers.isEmpty)
          const _EmptyState(
            title: 'No drivers added',
            subtitle: 'Add fleet drivers and keep their details up to date.',
          )
        else
          ...data.drivers.map(
            (driver) => _FleetListTile(
              icon: Icons.person_outline,
              title: driver.name,
              subtitle: driver.mobile,
              status: driver.verification,
              isActive: driver.isActive,
            ),
          ),
      ],
    );
  }

  Widget _sectionHeader(
    String title, {
    String? actionLabel,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (actionLabel != null)
            TextButton.icon(
              onPressed: _saving ? null : onTap,
              icon: const Icon(Icons.add),
              label: Text(actionLabel),
            ),
        ],
      ),
    );
  }

  Widget _orderCard(VendorDashboard dashboard, VendorOrder order) {
    final canAccept = {'Available', 'Assigned'}.contains(order.status);
    final isAvailable = order.status == 'Available';
    final nextAction = switch (order.status) {
      'Accepted' => 'Start trip',
      'En route' => 'Mark arrived',
      'Arrived' => 'Verify delivery',
      _ => null,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.service,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _StatusBadge(status: order.status),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              order.reference,
              style: const TextStyle(
                color: AppColors.muted,
                fontFamily: 'IBMPlexMono',
                fontSize: 12,
              ),
            ),
            if (order.location.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: AppColors.aqua,
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      order.location,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Text(
                  order.amount,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (order.distanceKm != null) ...[
                  const SizedBox(width: 12),
                  Text(
                    '${order.distanceKm!.toStringAsFixed(1)} km away',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ],
              ],
            ),
            if (order.vehicle != null || order.driver != null) ...[
              const SizedBox(height: 8),
              Text(
                [
                  if (order.vehicle != null) order.vehicle!,
                  if (order.driver != null) order.driver!,
                ].join(' · '),
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
            if (canAccept || nextAction != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  if (isAvailable)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving ? null : () => _rejectOrder(order),
                        child: const Text('Decline'),
                      ),
                    ),
                  if (isAvailable) const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving
                          ? null
                          : canAccept
                          ? () => _assignOrder(dashboard, order)
                          : () => _advanceOrder(order),
                      child: Text(canAccept ? 'Accept & assign' : nextAction!),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.aqua, size: 20),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _FleetListTile extends StatelessWidget {
  const _FleetListTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.isActive,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String status;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: AppColors.aqua),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(status),
            Text(
              isActive ? 'Active' : 'Inactive',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = status == 'Available'
        ? AppColors.aqua
        : status == 'Delivered'
        ? AppColors.teal700
        : status == 'Rejected' || status == 'Unavailable'
        ? AppColors.coralStrong
        : AppColors.muted;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          status,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          const Icon(
            Icons.local_shipping_outlined,
            color: AppColors.teal400,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.coralStrong),
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.all(Radius.circular(10)),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.coralStrong),
      ),
    );
  }
}

class _Assignment {
  const _Assignment(this.vehicleId, this.driverId);

  final String vehicleId;
  final String driverId;
}

class _AssignOrderSheet extends StatefulWidget {
  const _AssignOrderSheet({required this.vehicles, required this.drivers});

  final List<VendorVehicle> vehicles;
  final List<VendorDriver> drivers;

  @override
  State<_AssignOrderSheet> createState() => _AssignOrderSheetState();
}

class _AssignOrderSheetState extends State<_AssignOrderSheet> {
  String? _vehicleId;
  String? _driverId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Assign order',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _vehicleId,
              decoration: const InputDecoration(labelText: 'Fleet vehicle'),
              items: widget.vehicles
                  .map(
                    (vehicle) => DropdownMenuItem(
                      value: vehicle.id,
                      child: Text(vehicle.registrationNumber),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) => setState(() => _vehicleId = value),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _driverId,
              decoration: const InputDecoration(labelText: 'Driver'),
              items: widget.drivers
                  .map(
                    (driver) => DropdownMenuItem(
                      value: driver.id,
                      child: Text(driver.name),
                    ),
                  )
                  .toList(growable: false),
              onChanged: (value) => setState(() => _driverId = value),
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Accept order',
              onPressed: _vehicleId == null || _driverId == null
                  ? null
                  : () => Navigator.pop(
                      context,
                      _Assignment(_vehicleId!, _driverId!),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RejectOrderSheet extends StatelessWidget {
  const _RejectOrderSheet();

  static const _reasons = [
    'No vehicle available',
    'Outside service area',
    'Schedule conflict',
    'Unable to fulfil this service',
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Why are you declining?',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            ..._reasons.map(
              (reason) => ListTile(
                title: Text(reason),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(context, reason),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VehicleInput {
  const _VehicleInput(this.registration, this.capacity);

  final String registration;
  final int capacity;
}

class _AddVehicleDialog extends StatefulWidget {
  const _AddVehicleDialog();

  @override
  State<_AddVehicleDialog> createState() => _AddVehicleDialogState();
}

class _AddVehicleDialogState extends State<_AddVehicleDialog> {
  final _formKey = GlobalKey<FormState>();
  final _registration = TextEditingController();
  final _capacity = TextEditingController();

  @override
  void dispose() {
    _registration.dispose();
    _capacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add vehicle'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _registration,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Registration plate',
              ),
              validator: (value) => value == null || value.trim().length < 3
                  ? 'Enter a valid registration.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _capacity,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Capacity (litres)'),
              validator: (value) =>
                  int.tryParse(value ?? '') == null || int.parse(value!) <= 0
                  ? 'Enter a valid capacity.'
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _VehicleInput(
                _registration.text.trim().toUpperCase(),
                int.parse(_capacity.text),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _DriverInput {
  const _DriverInput(this.name, this.mobile, this.licence);

  final String name;
  final String mobile;
  final String licence;
}

class _AddDriverDialog extends StatefulWidget {
  const _AddDriverDialog();

  @override
  State<_AddDriverDialog> createState() => _AddDriverDialogState();
}

class _AddDriverDialogState extends State<_AddDriverDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _licence = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _mobile.dispose();
    _licence.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add driver'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Full name'),
                validator: (value) => value == null || value.trim().length < 2
                    ? 'Enter the driver name.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _mobile,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: const InputDecoration(
                  labelText: 'Mobile number',
                  prefixText: '+91  ',
                  counterText: '',
                ),
                validator: (value) => RegExp(r'^\d{10}$').hasMatch(value ?? '')
                    ? null
                    : 'Enter a valid 10-digit number.',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _licence,
                decoration: const InputDecoration(
                  labelText: 'Driving licence number',
                ),
                validator: (value) => value == null || value.trim().length < 3
                    ? 'Enter a valid licence number.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _DriverInput(
                _name.text.trim(),
                _mobile.text.trim(),
                _licence.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _DeliveryOtpDialog extends StatefulWidget {
  const _DeliveryOtpDialog();

  @override
  State<_DeliveryOtpDialog> createState() => _DeliveryOtpDialogState();
}

class _DeliveryOtpDialogState extends State<_DeliveryOtpDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Verify delivery'),
      content: TextField(
        controller: _controller,
        keyboardType: TextInputType.number,
        maxLength: 6,
        decoration: const InputDecoration(
          labelText: 'Customer OTP',
          counterText: '',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!RegExp(r'^\d{6}$').hasMatch(_controller.text)) return;
            Navigator.pop(context, _controller.text);
          },
          child: const Text('Verify'),
        ),
      ],
    );
  }
}
