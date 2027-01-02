import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/app_async_view.dart';
import '../../booking/domain/customer_order.dart';
import '../../booking/presentation/customer_repository_provider.dart';

class CustomerBookingsScreen extends ConsumerWidget {
  const CustomerBookingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(customerOrdersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My bookings')),
      body: AppAsyncView<List<CustomerOrder>>(
        value: orders,
        onRetry: () => ref.invalidate(customerOrdersProvider),
        errorBuilder: (error, _) => _LoadError(
          message: error is Exception
              ? error.toString()
              : 'Your bookings could not be loaded.',
          onRetry: () => ref.invalidate(customerOrdersProvider),
        ),
        dataBuilder: (items) {
          const completedStatuses = {'delivered', 'completed'};
          final activeBookings = items
              .where((order) {
                final status = order.status.toLowerCase();
                return status != 'cancelled' &&
                    !completedStatuses.contains(status);
              })
              .toList(growable: false);
          final completedBookings = items
              .where(
                (order) =>
                    completedStatuses.contains(order.status.toLowerCase()),
              )
              .toList(growable: false);
          final cancelledBookings = items
              .where((order) => order.status.toLowerCase() == 'cancelled')
              .toList(growable: false);
          return DefaultTabController(
            length: 3,
            child: Column(
              children: [
                TabBar(
                  tabs: [
                    Tab(text: 'Active (${activeBookings.length})'),
                    Tab(text: 'Completed (${completedBookings.length})'),
                    Tab(text: 'Cancelled (${cancelledBookings.length})'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _BookingsList(
                        orders: activeBookings,
                        emptyMessage: 'No active bookings.',
                        onRefresh: () =>
                            ref.refresh(customerOrdersProvider.future),
                      ),
                      _BookingsList(
                        orders: completedBookings,
                        emptyMessage: 'No completed bookings yet.',
                        onRefresh: () =>
                            ref.refresh(customerOrdersProvider.future),
                      ),
                      _BookingsList(
                        orders: cancelledBookings,
                        emptyMessage: 'No cancelled bookings.',
                        onRefresh: () =>
                            ref.refresh(customerOrdersProvider.future),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BookingsList extends StatelessWidget {
  const _BookingsList({
    required this.orders,
    required this.emptyMessage,
    required this.onRefresh,
  });

  final List<CustomerOrder> orders;
  final String emptyMessage;
  final Future<void> Function() onRefresh;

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
              itemBuilder: (context, index) =>
                  _BookingCard(order: orders[index]),
            ),
    );
  }
}

class _BookingCard extends ConsumerWidget {
  const _BookingCard({required this.order});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = order.scheduledFor;
    final canCancel = const {
      'pending_vendor',
      'vendor_assigned',
    }.contains(order.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.service,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _BookingStatus(status: order.status),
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
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: AppColors.aqua,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(order.location)),
              ],
            ),
            if (date != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 8),
                  Text(DateFormat('EEE, d MMM yyyy · h:mm a').format(date)),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  NumberFormat.currency(
                    locale: 'en_IN',
                    symbol: '₹',
                    decimalDigits: 0,
                  ).format(order.amountPaise / 100),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextButton.icon(
                  onPressed: () => context.push<void>(
                    '/customer/tracking?id=${Uri.encodeComponent(order.id)}&reference=${Uri.encodeComponent(order.reference)}',
                  ),
                  icon: const Icon(Icons.my_location_outlined),
                  label: const Text('Track Booking'),
                ),
                if (canCancel)
                  TextButton.icon(
                    onPressed: () => _cancelBooking(context, ref),
                    icon: const Icon(Icons.cancel_outlined),
                    label: const Text('Cancel booking'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.coralStrong,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancelBooking(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel booking?'),
        content: Text('Cancel booking ${order.reference}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep booking'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel booking'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(customerRepositoryProvider).cancelBooking(order.id);
      ref.invalidate(customerOrdersProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Booking cancelled.')));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }
}

class _BookingStatus extends StatelessWidget {
  const _BookingStatus({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      'pending_vendor' => 'Finding vendor',
      'vendor_assigned' => 'Vendor assigned',
      'en_route' => 'On the way',
      'arrived' => 'Arrived',
      'delivered' => 'Delivered',
      'cancelled' => 'Cancelled',
      _ => status.replaceAll('_', ' '),
    };
    final color = status == 'delivered'
        ? AppColors.teal700
        : status == 'cancelled'
        ? AppColors.coralStrong
        : AppColors.aqua;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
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

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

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
