import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/maps/app_map.dart';
import '../../../../core/theme/partner_theme_tokens.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../../../core/widgets/primary_button.dart';
import '../data/driver_location_tracker.dart';
import '../domain/driver_dashboard.dart';
import '../domain/driver_repository.dart';
import 'driver_repository_provider.dart';

class DriverRequestScreen extends ConsumerStatefulWidget {
  const DriverRequestScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<DriverRequestScreen> createState() =>
      _DriverRequestScreenState();
}

class DriverOrdersScreen extends ConsumerWidget {
  const DriverOrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(driverDashboardProvider);
    return Theme(
      data: PartnerTheme.apply(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(title: const Text('My orders')),
        body: dashboard.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_errorMessage(error), textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(driverDashboardProvider),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          ),
          data: (value) => _orders(context, ref, value.orders),
        ),
      ),
    );
  }

  Widget _orders(
    BuildContext context,
    WidgetRef ref,
    List<DriverOrder> orders,
  ) {
    final requests = orders.where((order) => order.isAvailable).toList();
    const activeStatuses = {
      'vendor_assigned',
      'accepted',
      'en_route',
      'arrived',
    };
    final active = orders
        .where(
          (order) =>
              !order.isAvailable && activeStatuses.contains(order.status),
        )
        .toList();
    final history = orders
        .where(
          (order) =>
              !order.isAvailable && !activeStatuses.contains(order.status),
        )
        .toList();
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(text: 'Requests (${requests.length})'),
              Tab(text: 'Active (${active.length})'),
              Tab(text: 'History (${history.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _DriverOrderList(
                  orders: requests,
                  emptyMessage: 'No delivery requests right now.',
                  onRefresh: () => ref.refresh(driverDashboardProvider.future),
                  onTap: (order) => _openOrder(context, order),
                ),
                _DriverOrderList(
                  orders: active,
                  emptyMessage: 'You have no active deliveries.',
                  onRefresh: () => ref.refresh(driverDashboardProvider.future),
                  onTap: (order) => _openOrder(context, order),
                ),
                _DriverOrderList(
                  orders: history,
                  emptyMessage:
                      'Past deliveries and closed requests will appear here.',
                  onRefresh: () => ref.refresh(driverDashboardProvider.future),
                  onTap: (order) => _openOrder(context, order),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _openOrder(BuildContext context, DriverOrder order) {
    final route = order.isAvailable
        ? '/driver/request/${order.id}'
        : order.status == 'en_route' || order.status == 'arrived'
        ? '/driver/trip/${order.id}'
        : '/driver/assigned/${order.id}';
    GoRouter.of(context).push<void>(route);
  }
}

class _DriverOrderList extends StatelessWidget {
  const _DriverOrderList({
    required this.orders,
    required this.emptyMessage,
    required this.onRefresh,
    required this.onTap,
  });

  final List<DriverOrder> orders;
  final String emptyMessage;
  final Future<void> Function() onRefresh;
  final ValueChanged<DriverOrder> onTap;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: orders.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.55,
                  child: Center(child: Text(emptyMessage)),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: orders.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final order = orders[index];
                return Card(
                  child: ListTile(
                    title: Text(order.service),
                    subtitle: Text(
                      '${order.reference} · ${order.location}\n${order.status.replaceAll('_', ' ')}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => onTap(order),
                  ),
                );
              },
            ),
    );
  }
}

class _DriverRequestScreenState extends ConsumerState<DriverRequestScreen> {
  static const _tokens = PartnerThemeTokens.light;
  static const _rejectionReasons = [
    'Vehicle under maintenance',
    'Driver not available right now',
    'Pickup too far from me',
    "Timing doesn't work for me",
    'Drop location not serviceable',
  ];

  bool _saving = false;
  String? _error;

  Future<void> _accept(DriverOrder order) async {
    final offerId = order.offerId;
    if (offerId == null) {
      setState(() => _error = 'This request is no longer available.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(driverRepositoryProvider)
          .acceptOrder(orderId: order.id, offerId: offerId);
      ref.invalidate(driverDashboardProvider);
      if (mounted) context.go('/home/delivery-partner');
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
      ref.invalidate(driverDashboardProvider);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reject(DriverOrder order) async {
    final reason = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _tokens.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => _RejectReasonSheet(reasons: _rejectionReasons),
    );
    if (reason == null || !mounted) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(driverRepositoryProvider)
          .rejectOrder(orderId: order.id, reason: reason);
      ref.invalidate(driverDashboardProvider);
      if (mounted) {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/home/delivery-partner');
        }
      }
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
      ref.invalidate(driverDashboardProvider);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(driverDashboardProvider);
    return Theme(
      data: PartnerTheme.apply(Theme.of(context)),
      child: Scaffold(
        body: SafeArea(
          top: false,
          child: dashboard.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, stackTrace) => _LoadFailure(
              message: _errorMessage(error),
              onRetry: () => ref.invalidate(driverDashboardProvider),
            ),
            data: (value) {
              final order = _findOrder(value, widget.orderId);
              if (order == null) {
                return _LoadFailure(
                  message: 'This delivery request is no longer available.',
                  onRetry: () => ref.invalidate(driverDashboardProvider),
                );
              }
              return _requestPage(order);
            },
          ),
        ),
      ),
    );
  }

  Widget _requestPage(DriverOrder order) {
    final expiresAt = order.offerExpiresAt;
    final expired = expiresAt == null || !expiresAt.isAfter(DateTime.now());
    final available = order.isAvailable && !expired;
    return Column(
      children: [
        SizedBox(
          height: 265,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _DriverMapPanel(order: order),
              Positioned(
                top: MediaQuery.paddingOf(context).top + 12,
                left: 16,
                right: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _RoundIconButton(
                      icon: Icons.arrow_back_rounded,
                      onPressed: () => context.pop(),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: _tokens.darkerSurface,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        available ? 'NEW REQUEST' : 'REQUEST UNAVAILABLE',
                        style: TextStyle(
                          color: _tokens.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (available)
                      _OfferCountdown(
                        expiresAt: expiresAt,
                        onExpired: () {
                          if (mounted) {
                            ref.invalidate(driverDashboardProvider);
                            setState(() {});
                          }
                        },
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _tokens.borderStrong,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.service.toUpperCase(),
                          style: TextStyle(
                            color: _tokens.primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          order.reference,
                          style: TextStyle(
                            color: _tokens.darkerSurface,
                            fontFamily: 'IBMPlexMono',
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _money(order.amountPaise),
                    style: TextStyle(
                      color: _tokens.darkerSurface,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _InfoCard(
                children: [
                  _LocationRow(
                    icon: Icons.storefront_outlined,
                    title: order.vendorName ?? 'Pickup point',
                    subtitle:
                        order.pickupAddress ?? 'Pickup address unavailable',
                  ),
                  const Divider(height: 22),
                  _LocationRow(
                    icon: Icons.location_on_outlined,
                    title: 'Deliver to',
                    subtitle: order.dropoffAddress ?? order.location,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _InfoCard(
                children: [
                  _DetailLine(
                    label: 'Service',
                    value: order.service,
                    icon: Icons.local_shipping_outlined,
                  ),
                  if (order.capacityLitres != null)
                    _DetailLine(
                      label: 'Capacity',
                      value: '${order.capacityLitres} L',
                      icon: Icons.water_drop_outlined,
                    ),
                  if (order.scheduledFor != null)
                    _DetailLine(
                      label: 'Scheduled',
                      value: DateFormat('EEE, d MMM · h:mm a')
                          .format(order.scheduledFor!),
                      icon: Icons.schedule_rounded,
                    ),
                  _DetailLine(
                    label: 'Payment',
                    value: order.paymentMethod == 'cash_due'
                        ? 'Cash due on delivery'
                        : 'Prepaid',
                    icon: order.paymentMethod == 'cash_due'
                        ? Icons.payments_outlined
                        : Icons.credit_card_rounded,
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                _InlineError(message: _error!),
              ],
              if (!available) ...[
                const SizedBox(height: 14),
                const _InlineError(
                  message:
                      'This request has expired or is no longer available.',
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => ref.invalidate(driverDashboardProvider),
                  child: const Text('Refresh requests'),
                ),
              ] else ...[
                const SizedBox(height: 18),
                PrimaryButton(
                  label: 'Accept order',
                  isBusy: _saving,
                  onPressed: _saving ? null : () => _accept(order),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _saving ? null : () => _reject(order),
                  child: Text(
                    'Reject request',
                    style: TextStyle(
                      color: _tokens.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class DriverAssignedOrderScreen extends ConsumerStatefulWidget {
  const DriverAssignedOrderScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<DriverAssignedOrderScreen> createState() =>
      _DriverAssignedOrderScreenState();
}

class _DriverAssignedOrderScreenState
    extends ConsumerState<DriverAssignedOrderScreen> {
  static const _tokens = PartnerThemeTokens.light;
  final _otpControllers = List.generate(4, (_) => TextEditingController());
  final _otpFocusNodes = List.generate(4, (_) => FocusNode());
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _otpControllers) {
      controller.dispose();
    }
    for (final focusNode in _otpFocusNodes) {
      focusNode.dispose();
    }
    super.dispose();
  }

  Future<void> _verifyDelivery(DriverOrder order) async {
    final otp = _otpControllers.map((controller) => controller.text).join();
    if (otp.length != 4) {
      setState(() => _error = 'Enter the 4-digit customer OTP.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(driverRepositoryProvider)
          .verifyDelivery(orderId: order.id, otp: otp);
      for (final controller in _otpControllers) {
        controller.clear();
      }
      ref.invalidate(driverDashboardProvider);
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(driverDashboardProvider);
    return Theme(
      data: PartnerTheme.apply(Theme.of(context)),
      child: Scaffold(
        body: dashboard.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _LoadFailure(
            message: _errorMessage(error),
            onRetry: () => ref.invalidate(driverDashboardProvider),
          ),
          data: (value) {
            final order = _findOrder(value, widget.orderId);
            if (order == null) {
              return const _LoadFailure(
                message: 'The assigned delivery could not be found.',
              );
            }
            return _assignedOrderPage(value.driver, order);
          },
        ),
      ),
    );
  }

  Widget _assignedOrderPage(DriverProfile driver, DriverOrder order) {
    final isDelivered = order.status == 'delivered';
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          backgroundColor: _tokens.white,
          foregroundColor: _tokens.darkerSurface,
          title: Text(
            'Assigned order',
            style: TextStyle(
              color: _tokens.darkerSurface,
              fontWeight: FontWeight.w800,
            ),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: _tokens.warningTint,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'ORDER LOCKED',
                style: TextStyle(
                  color: _tokens.darkerSurface,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DriverMapPanel(order: order, height: 220),
                const SizedBox(height: 16),
                Text(
                  order.reference,
                  style: TextStyle(
                    color: _tokens.darkerSurface,
                    fontSize: 21,
                    fontFamily: 'IBMPlexMono',
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _InfoCard(
                  children: [
                    _DetailLine(
                      label: 'Assigned by',
                      value: order.vendorName ?? 'Delivery partner network',
                      icon: Icons.storefront_outlined,
                    ),
                    _DetailLine(
                      label: 'Driver',
                      value: driver.name,
                      icon: Icons.person_outline_rounded,
                    ),
                    if (order.vehicleRegistration != null)
                      _DetailLine(
                        label: 'Vehicle',
                        value: order.vehicleRegistration!,
                        icon: Icons.local_shipping_outlined,
                      ),
                    if (order.vehicleCapacityLitres != null)
                      _DetailLine(
                        label: 'Vehicle capacity',
                        value: '${order.vehicleCapacityLitres} L',
                        icon: Icons.water_drop_outlined,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _InfoCard(
                  children: [
                    _LocationRow(
                      icon: Icons.storefront_outlined,
                      title: 'Pickup',
                      subtitle:
                          order.pickupAddress ?? 'Pickup point unavailable',
                    ),
                    const Divider(height: 22),
                    _LocationRow(
                      icon: Icons.location_on_outlined,
                      title: 'Customer delivery',
                      subtitle: order.dropoffAddress ?? order.location,
                    ),
                    if (order.accessNotes != null) ...[
                      const Divider(height: 22),
                      _LocationRow(
                        icon: Icons.info_outline_rounded,
                        title: 'Access notes',
                        subtitle: order.accessNotes!,
                      ),
                    ],
                    if (order.paymentMethod == 'cash_due') ...[
                      const Divider(height: 22),
                      _DetailLine(
                        label: 'Payment',
                        value: 'Cash due on delivery',
                        icon: Icons.payments_outlined,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                _DocumentList(
                  title: 'Driver documents',
                  documents: driver.documents,
                ),
                const SizedBox(height: 12),
                _DocumentList(
                  title: 'Vehicle documents',
                  documents: order.vehicleDocuments,
                ),
                const SizedBox(height: 16),
                _TripProgress(status: order.status),
                if (order.status != 'delivered') ...[
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'Open trip controls',
                    onPressed: () =>
                        context.push<void>('/driver/trip/${order.id}'),
                  ),
                ],
                const SizedBox(height: 12),
                if (order.status == 'arrived')
                  _InfoCard(
                    children: [
                      Text(
                        'Verify after unloading',
                        style: TextStyle(
                          color: _tokens.darkerSurface,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Ask the customer for their 4-digit delivery OTP only after unloading is complete.',
                        style: TextStyle(color: _tokens.muted, height: 1.4),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(4, (index) {
                          return SizedBox(
                            width: 58,
                            child: TextField(
                              controller: _otpControllers[index],
                              focusNode: _otpFocusNodes[index],
                              keyboardType: TextInputType.number,
                              textAlign: TextAlign.center,
                              maxLength: 1,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                counterText: '',
                                filled: true,
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                              ),
                              onChanged: (value) {
                                if (value.isNotEmpty && index < 3) {
                                  _otpFocusNodes[index + 1].requestFocus();
                                }
                              },
                            ),
                          );
                        }),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        _InlineError(message: _error!),
                      ],
                      const SizedBox(height: 16),
                      PrimaryButton(
                        label: 'Verify and complete delivery',
                        isBusy: _saving,
                        onPressed: _saving
                            ? null
                            : () => _verifyDelivery(order),
                      ),
                    ],
                  )
                else if (isDelivered)
                  const _InfoCard(
                    children: [
                      _StatusNotice(
                        icon: Icons.check_circle_rounded,
                        title: 'Delivery completed',
                        subtitle: 'The customer OTP was verified.',
                      ),
                    ],
                  ),
                if (!isDelivered)
                  Align(
                    alignment: Alignment.center,
                    child: TextButton.icon(
                      onPressed: () => context.push<void>(
                        '/driver/access-issue/${order.id}',
                      ),
                      icon: const Icon(Icons.report_problem_outlined),
                      label: const Text('Report an access issue'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class DriverAccessIssueScreen extends ConsumerStatefulWidget {
  const DriverAccessIssueScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<DriverAccessIssueScreen> createState() =>
      _DriverAccessIssueScreenState();
}

class _DriverAccessIssueScreenState
    extends ConsumerState<DriverAccessIssueScreen> {
  static const _categories = {
    'gate_access': 'Gate or building access issue',
    'customer_unreachable': 'Customer is unreachable',
    'incorrect_address': 'Delivery address is incorrect',
    'safety_concern': 'Safety concern',
    'vehicle_breakdown': 'Vehicle breakdown',
    'other': 'Other',
  };
  final _detailsController = TextEditingController();
  String? _category;
  bool _saving = false;
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final category = _category;
    final details = _detailsController.text.trim();
    if (category == null || details.length < 2) {
      setState(
        () => _error = 'Choose an issue type and add a short description.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(driverRepositoryProvider)
          .reportIssue(
            orderId: widget.orderId,
            category: category,
            details: details,
          );
      ref.invalidate(driverDashboardProvider);
      if (mounted) setState(() => _submitted = true);
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Theme(
      data: PartnerTheme.apply(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(title: const Text('Report an issue')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Tell us what’s blocking this delivery.',
              style: TextStyle(
                color: tokens.darkerSurface,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'The report will be attached to this order and shared with dispatch.',
              style: TextStyle(color: tokens.muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            if (_submitted)
              const _StatusNotice(
                icon: Icons.check_circle_rounded,
                title: 'Issue reported',
                subtitle: 'Dispatch has been notified about this delivery.',
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Issue type',
                  border: OutlineInputBorder(),
                ),
                items: _categories.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(growable: false),
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _category = value),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _detailsController,
                minLines: 4,
                maxLines: 6,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Details',
                  hintText: 'Describe the access problem or help you need.',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                _InlineError(message: _error!),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                label: 'Send report',
                isBusy: _saving,
                onPressed: _saving ? null : _submit,
              ),
            ],
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => context.pop(),
              child: Text(_submitted ? 'Back to order' : 'Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

class DriverTripControlsScreen extends ConsumerStatefulWidget {
  const DriverTripControlsScreen({required this.orderId, super.key});

  final String orderId;

  @override
  ConsumerState<DriverTripControlsScreen> createState() =>
      _DriverTripControlsScreenState();
}

class _DriverTripControlsScreenState
    extends ConsumerState<DriverTripControlsScreen> {
  static const _tokens = PartnerThemeTokens.light;
  DriverLocationTracker? _locationTracker;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _locationTracker?.removeSource(this);
    super.dispose();
  }

  Future<void> _advance(DriverOrder order) async {
    final nextStatus = order.status == 'en_route' ? 'arrived' : 'en_route';
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(driverRepositoryProvider)
          .updateOrderStatus(orderId: order.id, status: nextStatus);
      ref.invalidate(driverDashboardProvider);
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(driverDashboardProvider);
    return Theme(
      data: PartnerTheme.apply(Theme.of(context)),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Trip controls'),
          actions: [
            IconButton(
              tooltip: 'Contact support',
              onPressed: () =>
                  context.push<void>('/driver/access-issue/${widget.orderId}'),
              icon: const Icon(Icons.support_agent_rounded),
            ),
          ],
        ),
        body: dashboard.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _LoadFailure(
            message: _errorMessage(error),
            onRetry: () => ref.invalidate(driverDashboardProvider),
          ),
          data: (value) {
            final order = _findOrder(value, widget.orderId);
            if (order == null) {
              return const _LoadFailure(
                message: 'The assigned delivery could not be found.',
              );
            }
            return _tripPage(order);
          },
        ),
      ),
    );
  }

  Widget _tripPage(DriverOrder order) {
    final tracker = ref.read(driverLocationTrackerProvider);
    _locationTracker = tracker;
    tracker.updateBookings(
      this,
      order.status == 'en_route' || order.status == 'arrived'
          ? [order.id]
          : const [],
      onError: (message) {
        if (mounted) setState(() => _error = message);
      },
    );
    final canAdvance =
        order.status == 'vendor_assigned' ||
        order.status == 'accepted' ||
        order.status == 'en_route';
    final nextLabel = order.status == 'en_route'
        ? 'Slide to mark arrived'
        : 'Slide to start trip';
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
      children: [
        _DriverMapPanel(order: order, height: 260),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Text(
                order.reference,
                style: TextStyle(
                  color: _tokens.darkerSurface,
                  fontSize: 20,
                  fontFamily: 'IBMPlexMono',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            _StatusPill(status: order.status),
          ],
        ),
        const SizedBox(height: 12),
        _TripProgress(status: order.status),
        const SizedBox(height: 12),
        _InfoCard(
          children: [
            _LocationRow(
              icon: Icons.storefront_outlined,
              title: order.vendorName ?? 'Pickup',
              subtitle: order.pickupAddress ?? 'Pickup point unavailable',
              trailing: _LocationActions(
                phone: order.pickupContact,
                latitude: order.pickupLatitude,
                longitude: order.pickupLongitude,
              ),
            ),
            const Divider(height: 22),
            _LocationRow(
              icon: Icons.location_on_outlined,
              title: order.customerName ?? 'Customer delivery',
              subtitle: order.dropoffAddress ?? order.location,
              trailing: _LocationActions(
                phone: order.customerPhone,
                latitude: order.latitude,
                longitude: order.longitude,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _InfoCard(
          children: [
            _DetailLine(
              label: 'Payment',
              value: order.paymentMethod == 'cash_due'
                  ? 'Collect cash after unloading'
                  : 'Prepaid',
              icon: Icons.payments_outlined,
            ),
            if (order.accessNotes != null)
              _DetailLine(
                label: 'Access notes',
                value: order.accessNotes!,
                icon: Icons.info_outline_rounded,
              ),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          _InlineError(message: _error!),
        ],
        if (canAdvance) ...[
          const SizedBox(height: 18),
          _SlideAction(
            label: _saving ? 'Updating trip…' : nextLabel,
            onComplete: _saving ? null : () => _advance(order),
          ),
        ] else if (order.status == 'arrived') ...[
          const SizedBox(height: 18),
          const _StatusNotice(
            icon: Icons.inventory_2_outlined,
            title: 'At the delivery location',
            subtitle: 'Complete unloading, then verify the customer OTP on the assigned order.',
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => context.push<void>('/driver/assigned/${order.id}'),
            child: const Text('Open delivery verification'),
          ),
        ] else if (order.status == 'delivered')
          const _StatusNotice(
            icon: Icons.check_circle_rounded,
            title: 'Trip complete',
            subtitle: 'This delivery has been completed and verified.',
          ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () =>
              context.push<void>('/driver/access-issue/${order.id}'),
          icon: const Icon(Icons.support_agent_rounded),
          label: const Text('Report a breakdown or get help'),
        ),
      ],
    );
  }
}

class _RejectReasonSheet extends StatefulWidget {
  const _RejectReasonSheet({required this.reasons});

  final List<String> reasons;

  @override
  State<_RejectReasonSheet> createState() => _RejectReasonSheetState();
}

class _RejectReasonSheetState extends State<_RejectReasonSheet> {
  static const _tokens = PartnerThemeTokens.light;
  String? _selected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AppSheet(
        title: 'Why can’t you take this request?',
        description:
            'Choose a reason before rejecting so we can update the request.',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _tokens.borderStrong,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Why can’t you take this request?',
              style: TextStyle(
                color: _tokens.darkerSurface,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose a reason before rejecting so we can update the request.',
              style: TextStyle(color: _tokens.muted, height: 1.35),
            ),
            const SizedBox(height: 12),
            ...widget.reasons.map((reason) {
              final selected = _selected == reason;
              return InkWell(
                onTap: () => setState(() => _selected = reason),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        selected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: selected ? _tokens.primary : _tokens.hint,
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Text(reason)),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            PrimaryButton(
              label: 'Confirm rejection',
              backgroundColor: _tokens.danger,
              onPressed: _selected == null
                  ? null
                  : () => Navigator.of(context).pop(_selected),
            ),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Keep request'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OfferCountdown extends StatefulWidget {
  const _OfferCountdown({required this.expiresAt, required this.onExpired});

  final DateTime expiresAt;
  final VoidCallback onExpired;

  @override
  State<_OfferCountdown> createState() => _OfferCountdownState();
}

class _OfferCountdownState extends State<_OfferCountdown> {
  Timer? _timer;
  late int _secondsRemaining;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(_updateRemaining);
      if (_secondsRemaining == 0 && !_notified) {
        _notified = true;
        widget.onExpired();
      }
    });
  }

  void _updateRemaining() {
    _secondsRemaining = widget.expiresAt.difference(DateTime.now()).inSeconds;
    if (_secondsRemaining < 0) _secondsRemaining = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final minutes = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return Container(
      width: 66,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: PartnerThemeTokens.light.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        '$minutes:$seconds',
        textAlign: TextAlign.center,
        style: TextStyle(
          color: PartnerThemeTokens.light.darkerSurface,
          fontFamily: 'IBMPlexMono',
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _DriverMapPanel extends StatelessWidget {
  const _DriverMapPanel({required this.order, this.height});

  final DriverOrder order;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final pickupLat = order.pickupLatitude;
    final pickupLng = order.pickupLongitude;
    final dropLat = order.latitude;
    final dropLng = order.longitude;
    if (pickupLat == null ||
        pickupLng == null ||
        dropLat == null ||
        dropLng == null) {
      return Container(
        height: height,
        color: const Color(0xFFE6EEF0),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.map_outlined,
                color: PartnerThemeTokens.light.primary,
                size: 34,
              ),
              const SizedBox(height: 8),
              Text(
                'Route map unavailable',
                style: TextStyle(
                  color: PartnerThemeTokens.light.darkerSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final pickup = AppMapPoint(pickupLat, pickupLng);
    final dropoff = AppMapPoint(dropLat, dropLng);
    return SizedBox(
      height: height,
      child: AppMap(
        initialCamera: AppMapCamera(
          center: AppMapPoint(
            (pickup.latitude + dropoff.latitude) / 2,
            (pickup.longitude + dropoff.longitude) / 2,
          ),
          zoom: 11,
        ),
        markers: [
          AppMapMarker(id: 'pickup', point: pickup, title: 'Pickup'),
          AppMapMarker(id: 'dropoff', point: dropoff, title: 'Delivery'),
        ],
        polylines: [
          AppMapPolyline(
            id: 'route',
            points: [pickup, dropoff],
            color: PartnerThemeTokens.light.primary,
            width: 4,
          ),
        ],
      ),
    );
  }
}

class _LocationActions extends StatelessWidget {
  const _LocationActions({this.phone, this.latitude, this.longitude});

  final String? phone;
  final double? latitude;
  final double? longitude;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Navigate',
          visualDensity: VisualDensity.compact,
          onPressed: latitude == null || longitude == null
              ? null
              : () => _openUri(
                  context,
                  Uri.https('www.google.com', '/maps/dir/', {
                    'api': '1',
                    'destination': '$latitude,$longitude',
                  }),
                ),
          icon: const Icon(Icons.navigation_outlined),
        ),
        IconButton(
          tooltip: 'Call',
          visualDensity: VisualDensity.compact,
          onPressed: phone == null
              ? null
              : () => _openUri(context, Uri(scheme: 'tel', path: phone)),
          icon: const Icon(Icons.call_outlined),
        ),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PartnerThemeTokens.light.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PartnerThemeTokens.light.borderStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tokens.primary, size: 21),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: tokens.darkerSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(color: tokens.muted, height: 1.35),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tokens.primary, size: 19),
          const SizedBox(width: 10),
          SizedBox(
            width: 86,
            child: Text(label, style: TextStyle(color: tokens.muted)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: tokens.darkerSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TripProgress extends StatelessWidget {
  const _TripProgress({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    final activeIndex = switch (status) {
      'vendor_assigned' => 0,
      'accepted' || 'en_route' => 1,
      'arrived' => 2,
      'delivered' => 5,
      _ => 0,
    };
    const labels = [
      'Locked',
      'In transit',
      'Arrived',
      'OTP',
      'Unloading',
      'Done',
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      decoration: BoxDecoration(
        color: tokens.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.borderStrong),
      ),
      child: Row(
        children: List.generate(labels.length, (index) {
          final complete = index < activeIndex;
          final current = index == activeIndex;
          return Expanded(
            child: Column(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: complete || current
                        ? tokens.primary
                        : tokens.pageBackground,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: complete || current
                          ? tokens.primary
                          : tokens.borderStrong,
                    ),
                  ),
                  child: complete
                      ? Icon(Icons.check, size: 14, color: tokens.white)
                      : current
                      ? Icon(Icons.circle, size: 7, color: tokens.white)
                      : null,
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels[index],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: current || complete
                          ? tokens.primary
                          : tokens.muted,
                      fontSize: 9,
                      fontWeight: current ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'vendor_assigned' => 'Assigned',
      'accepted' => 'Accepted',
      'en_route' => 'On the way',
      'arrived' => 'Arrived',
      'delivered' => 'Completed',
      _ => status.replaceAll('_', ' '),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: PartnerThemeTokens.light.warningTint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: PartnerThemeTokens.light.darkerSurface,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _DocumentList extends StatelessWidget {
  const _DocumentList({required this.title, required this.documents});

  final String title;
  final List<DriverDocument> documents;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return _InfoCard(
      children: [
        Text(
          title,
          style: TextStyle(
            color: tokens.darkerSurface,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        if (documents.isEmpty)
          Text(
            'No documents on file',
            style: TextStyle(color: tokens.muted, fontSize: 13),
          )
        else
          ...documents.map(
            (document) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Icon(
                    document.verification == 'approved'
                        ? Icons.verified_outlined
                        : Icons.description_outlined,
                    color: document.verification == 'approved'
                        ? tokens.success
                        : tokens.muted,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      document.type.replaceAll('_', ' ').toUpperCase(),
                      style: TextStyle(
                        color: tokens.darkerSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    document.expiresOn == null
                        ? document.verification
                        : 'Expires ${DateFormat('d MMM yyyy').format(document.expiresOn!)}',
                    style: TextStyle(color: tokens.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _SlideAction extends StatefulWidget {
  const _SlideAction({required this.label, required this.onComplete});

  final String label;
  final VoidCallback? onComplete;

  @override
  State<_SlideAction> createState() => _SlideActionState();
}

class _SlideActionState extends State<_SlideAction> {
  double _dragDistance = 0;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return LayoutBuilder(
      builder: (context, constraints) {
        const knobSize = 52.0;
        final maxDrag = constraints.maxWidth - knobSize - 16;
        return Container(
          height: 64,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: tokens.darkSurface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Center(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    color: tokens.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Positioned(
                left: _dragDistance,
                child: GestureDetector(
                  onHorizontalDragUpdate: widget.onComplete == null
                      ? null
                      : (details) => setState(() {
                          _dragDistance = (_dragDistance + details.delta.dx)
                              .clamp(0, maxDrag)
                              .toDouble();
                        }),
                  onHorizontalDragEnd: widget.onComplete == null
                      ? null
                      : (_) {
                          if (_dragDistance > maxDrag * 0.75) {
                            widget.onComplete!();
                          }
                          setState(() => _dragDistance = 0);
                        },
                  child: Container(
                    width: knobSize,
                    height: knobSize,
                    decoration: BoxDecoration(
                      color: tokens.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      color: tokens.primary,
                      size: 30,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusNotice extends StatelessWidget {
  const _StatusNotice({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: tokens.borderStrong),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tokens.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tokens.darkerSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(color: tokens.muted, height: 1.4),
                ),
              ],
            ),
          ),
        ],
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
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PartnerThemeTokens.light.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(color: PartnerThemeTokens.light.danger),
      ),
    );
  }
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: PartnerThemeTokens.light.white,
      shape: const CircleBorder(),
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, color: PartnerThemeTokens.light.darkerSurface),
      ),
    );
  }
}

DriverOrder? _findOrder(DriverDashboard dashboard, String orderId) {
  for (final order in dashboard.orders) {
    if (order.id == orderId) return order;
  }
  return null;
}

String _errorMessage(Object error) => error is DriverRequestException
    ? error.message
    : 'The delivery details could not be loaded.';

String _money(int paise) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
).format(paise / 100);

Future<void> _openUri(BuildContext context, Uri uri) async {
  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This action is not available on this device.'),
        ),
      );
    }
  } on PlatformException {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This action could not be opened.')),
      );
    }
  }
}
