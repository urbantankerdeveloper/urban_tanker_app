import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../app/auth_feature_flags.dart';
import '../app/providers.dart';
import '../core/design_system/design_system.dart';
import '../models/booking.dart';
import '../models/booking_service_form.dart';
import '../models/payment.dart';
import '../services/friendly_error.dart';
import '../services/api_client.dart';
import '../services/payment/online_payment_flow.dart';
import '../services/payment/payment_checkout.dart';
import '../services/realtime_service.dart';
import 'common/booking_format.dart';
import 'common/live_fleet_map.dart';
import 'home/booking/payment_failure_screen.dart';
import 'home/customer/delivered_rating_screen.dart';
import 'home/booking/cancel_booking_flow.dart';

LatLng? _mapPoint(double? latitude, double? longitude) {
  if (latitude == null ||
      longitude == null ||
      !latitude.isFinite ||
      !longitude.isFinite ||
      latitude < -90 ||
      latitude > 90 ||
      longitude < -180 ||
      longitude > 180) {
    return null;
  }
  return LatLng(latitude, longitude);
}

String _paymentMethodLabel(String? method) => switch (method) {
  'wallet' => 'Urban Tanker wallet',
  'gateway' => 'Online payment',
  'cod' => 'Cash on delivery',
  _ => 'Not provided',
};

/// One booking: progress, delivery location, driver, live tracking, order
/// summary, and the actions that the status allows.
class BookingDetailsScreen extends ConsumerStatefulWidget {
  const BookingDetailsScreen({
    required this.booking,
    this.onBookAgain,
    super.key,
  });

  final Booking booking;
  final Future<void> Function(Booking booking)? onBookAgain;

  @override
  ConsumerState<BookingDetailsScreen> createState() =>
      _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends ConsumerState<BookingDetailsScreen>
    with WidgetsBindingObserver {
  Booking get booking => widget.booking;

  RealtimeService? _realtime;
  StreamSubscription<RealtimeEvent>? _realtimeSubscription;
  Timer? _refreshTimer;
  bool _liveUpdatesConnected = false;
  bool _inForeground = true;
  String? _liveUpdatesError;
  Future<PaymentReceipt?>? _receiptFuture;
  bool _payingOnline = false;
  bool _cancelling = false;
  bool _multiServiceActionPending = false;

  static const _payOnlineStatuses = {
    'pending_vendor',
    'vendor_assigned',
    'accepted',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectRealtime();
    _startRefreshTimer();
    _receiptFuture = _loadReceipt();
  }

  /// Polling is only a fallback. It runs while the live connection is down and
  /// the app is in the foreground.
  void _startRefreshTimer() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    if (!_inForeground || _liveUpdatesConnected) return;
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refreshTracking(),
    );
  }

  void _connectRealtime() {
    try {
      final controller = ref.read(appControllerProvider);
      final realtime = controller.realtime;
      if (realtime == null) {
        setState(() => _liveUpdatesError = 'Realtime connection unavailable.');
        return;
      }
      _realtime = realtime;
      _liveUpdatesConnected = realtime.isConnected;
      _realtimeSubscription = realtime.events.listen(
        (event) => _onRealtimeEvent(event.name, event.payload),
      );
      realtime.joinBooking(widget.booking.id);
    } catch (error) {
      if (mounted) setState(() => _liveUpdatesError = friendlyError(error));
    }
  }

  void _onRealtimeEvent(String event, dynamic payload) {
    if (event == 'disconnect' || event == 'connect_error') {
      if (mounted) {
        setState(() {
          _liveUpdatesConnected = false;
          _liveUpdatesError = payload.toString();
        });
        _startRefreshTimer();
      }
      return;
    }
    if (event == 'connected') {
      _realtime?.joinBooking(widget.booking.id);
      if (mounted) {
        setState(() {
          _liveUpdatesConnected = true;
          _liveUpdatesError = null;
        });
        _startRefreshTimer();
      }
      return;
    }
    if (payload is! Map ||
        payload['bookingId']?.toString() != widget.booking.id) {
      return;
    }
    if (event == 'booking.location.updated' ||
        event == 'booking.updated' ||
        event == 'notification.created') {
      _refreshTracking();
      if (event != 'booking.location.updated') {
        ref.invalidate(bookingsProvider);
      }
    }
  }

  void _refreshTracking() {
    if (!mounted) return;
    ref.invalidate(bookingTrackingProvider(widget.booking.id));
  }

  /// Payment detail for a receipt. A failed lookup is not fatal: the booking
  /// still shows its stored status and the user can retry the check.
  Future<PaymentReceipt?> _loadReceipt() =>
      ref.read(appControllerProvider).api.getPaymentDetails(widget.booking.id);

  void _refreshReceipt() {
    if (!mounted) return;
    setState(() => _receiptFuture = _loadReceipt());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _inForeground = true;
      _refreshTracking();
      _startRefreshTimer();
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _inForeground = false;
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _realtimeSubscription?.cancel();
    _realtime?.leaveBooking(widget.booking.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentBookings = AuthFeatureFlags.multiServiceOrders
        ? ref.watch(bookingsProvider).value?.items ?? const <Booking>[]
        : const <Booking>[];
    final booking =
        currentBookings
            .where((item) => item.id == widget.booking.id)
            .firstOrNull ??
        widget.booking;
    final colors = context.colors;
    final theme = Theme.of(context);
    final tracking = ref.watch(bookingTrackingProvider(booking.id));
    final snapshot = tracking.value;
    final currentStatus = (snapshot?.status ?? booking.status).toLowerCase();
    final progress = bookingProgressIndex(currentStatus);
    final finished = progress == bookingProgressSteps.length - 1;
    final latitude = booking.latitude;
    final longitude = booking.longitude;
    final destination = _mapPoint(latitude, longitude);
    final vehicle = snapshot?.trackingAvailable == true
        ? _mapPoint(snapshot?.latitude, snapshot?.longitude)
        : null;
    final isMultiServiceOrder =
        AuthFeatureFlags.multiServiceOrders && booking.orderItems.isNotEmpty;
    final changesAllowed =
        !isMultiServiceOrder &&
        !{
          'delivered',
          'cancelled',
          'canceled',
          'rejected',
        }.contains(currentStatus);
    final canCancel =
        !isMultiServiceOrder && canCancelBookingStatus(currentStatus);
    final canBookAgain =
        canBookAgainStatus(currentStatus) && widget.onBookAgain != null;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 220,
            foregroundColor: colors.onHero,
            actions: [
              IconButton(
                tooltip: 'Refresh tracking',
                onPressed: _refreshTracking,
                icon: const Icon(Icons.refresh),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsetsDirectional.only(
                start: 56,
                end: 56,
                bottom: 14,
              ),
              title: Text(
                booking.reference,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.onHero,
                ),
              ),
              background: _Header(
                location: booking.location,
                status: currentStatus,
                liveConnected: _liveUpdatesConnected,
              ),
            ),
          ),
          SliverPadding(
            padding: AppPageInsets.withSafeAreaBottom(
              context,
              AppPageInsets.standard,
            ),
            sliver: SliverList.list(
              children: [
                const _SectionTitle('Progress'),
                if (progress != null)
                  SurfaceCard(
                    child: Timeline(
                      steps: [
                        for (var i = 0; i < bookingProgressSteps.length; i++)
                          TimelineStep(
                            title: bookingProgressSteps[i],
                            state: i < progress || (finished && i == progress)
                                ? TimelineState.done
                                : i == progress
                                ? TimelineState.current
                                : TimelineState.upcoming,
                          ),
                      ],
                    ),
                  )
                else
                  _Notice(
                    icon: Icons.cancel_outlined,
                    text: currentStatus.toLowerCase() == 'rejected'
                        ? 'This booking was rejected.'
                        : 'This booking was cancelled.',
                    tone: colors.danger,
                  ),
                const SizedBox(height: AppSpace.xl),
                const _SectionTitle('Delivery location'),
                if (destination != null || vehicle != null) ...[
                  ClipRRect(
                    borderRadius: AppRadius.cardBorder,
                    child: SizedBox(
                      height: 180,
                      child: LiveFleetMap(
                        vehicle: vehicle,
                        destination: destination,
                        timeline: bookingProgressSteps,
                        status: currentStatus,
                        lastUpdated: snapshot?.recordedAt,
                        accuracyMeters: snapshot?.accuracy,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                ],
                SurfaceCard(
                  child: _Rows([
                    AppListRow(
                      leading: const Icon(Icons.place_outlined),
                      title: booking.location,
                      subtitle: latitude != null && longitude != null
                          ? 'Coordinates: ${latitude.toStringAsFixed(5)}, '
                                '${longitude.toStringAsFixed(5)}'
                          : null,
                    ),
                    if (booking.notes != null &&
                        booking.notes!.trim().isNotEmpty)
                      AppListRow(
                        leading: const Icon(Icons.info_outline),
                        title: 'Access notes',
                        subtitle: booking.notes,
                      ),
                  ]),
                ),
                if (isMultiServiceOrder) ...[
                  const SizedBox(height: AppSpace.md),
                  SurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Service actions',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        for (final item in booking.orderItems)
                          if (const {
                            'pending',
                            'pending_vendor',
                            'offered',
                          }.contains(item.status.toLowerCase()))
                            TextButton.icon(
                              onPressed: _multiServiceActionPending
                                  ? null
                                  : () => _cancelMultiServiceItem(
                                      context,
                                      ref,
                                      item,
                                    ),
                              icon: const Icon(Icons.cancel_outlined),
                              label: Text('Cancel ${item.serviceName}'),
                            ),
                        for (final fulfilment in booking.fulfilments)
                          if (fulfilment.status.toLowerCase() == 'arrived')
                            TextButton.icon(
                              onPressed: _multiServiceActionPending
                                  ? null
                                  : () => _requestMultiServiceDeliveryOtp(
                                      context,
                                      ref,
                                      fulfilment,
                                    ),
                              icon: const Icon(Icons.password_outlined),
                              label: const Text('Request delivery OTP'),
                            )
                          else if (fulfilment.status.toLowerCase() ==
                              'delivered')
                            TextButton.icon(
                              onPressed: _multiServiceActionPending
                                  ? null
                                  : () => _rateMultiServiceFulfilment(
                                      context,
                                      ref,
                                      fulfilment,
                                    ),
                              icon: const Icon(Icons.star_outline),
                              label: const Text('Rate service'),
                            ),
                        if (_multiServiceActionPending)
                          const LinearProgressIndicator(),
                      ],
                    ),
                  ),
                ],
                if (booking.cancellationReason != null &&
                    booking.cancellationReason!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  _Notice(
                    icon: Icons.report_outlined,
                    text: 'Cancellation reason: ${booking.cancellationReason}',
                    tone: colors.warning,
                  ),
                ],
                const SizedBox(height: AppSpace.xl),
                _LiveTrackingSection(
                  tracking: tracking,
                  liveUpdatesError: _liveUpdatesError,
                  onRetry: _refreshTracking,
                ),
                const SizedBox(height: AppSpace.xl),
                const _SectionTitle('Booking details'),
                SurfaceCard(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 600 ? 2 : 1;
                      final width = columns == 2
                          ? (constraints.maxWidth - AppSpace.md) / 2
                          : constraints.maxWidth;
                      final phone =
                          booking.customerPhone ??
                          booking.services
                              .map((service) => service.phone)
                              .firstWhere(
                                (value) => value?.trim().isNotEmpty == true,
                                orElse: () => null,
                              );
                      final items = <(String, String)>[
                        ('Status', currentStatus.replaceAll('_', ' ')),
                        if (booking.quotedAmountRupees != null)
                          (
                            'Total',
                            '₹${booking.quotedAmountRupees!.toStringAsFixed(2)}',
                          ),
                        (
                          'Delivery date',
                          formatBookingDate(booking.deliveryDate),
                        ),
                        ('Delivery location', booking.location),
                        if ((booking.customerName ?? '').trim().isNotEmpty)
                          ('Customer', booking.customerName!.trim()),
                        if ((phone ?? '').trim().isNotEmpty)
                          ('Contact', phone!.trim()),
                        if ((booking.customerEmail ?? '').trim().isNotEmpty)
                          ('Email', booking.customerEmail!.trim()),
                        (
                          'Payment method',
                          _paymentMethodLabel(booking.paymentMethod),
                        ),
                        if (booking.paymentStatus != null &&
                            booking.paymentStatus!.isNotEmpty)
                          (
                            'Payment status',
                            bookingPaymentLabel(
                              booking.normalizedPaymentStatus,
                            ),
                          ),
                      ];
                      return Wrap(
                        spacing: AppSpace.md,
                        runSpacing: AppSpace.md,
                        children: [
                          for (final (label, value) in items)
                            SizedBox(
                              width: width,
                              child: _BookingDetailItem(
                                label: label,
                                value: value,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                if (booking.normalizedPaymentStatus != 'cod') ...[
                  const SizedBox(height: AppSpace.md),
                  PaymentReceiptSection(
                    future: _receiptFuture,
                    showCheckAction: true,
                    canPayOnline:
                        booking.paymentMethod == 'gateway' &&
                        _payOnlineStatuses.contains(currentStatus),
                    isPayingOnline: _payingOnline,
                    onCheck: _refreshReceipt,
                    onPayOnline: () =>
                        _payOnlineNow(context, ref, switchFromCod: false),
                  ),
                ],
                const SizedBox(height: AppSpace.xl),
                const _SectionTitle('Order'),
                SurfaceCard(
                  child: _Rows([
                    if (AuthFeatureFlags.multiServiceOrders &&
                        booking.orderItems.isNotEmpty)
                      for (final item in booking.orderItems)
                        AppListRow(
                          leading: const Icon(Icons.local_shipping_outlined),
                          title: item.serviceName,
                          subtitle: [
                            'Status: ${item.status.replaceAll('_', ' ')}',
                            if (item.details.quantity.trim().isNotEmpty)
                              'Quantity/capacity: ${item.details.quantity}',
                            if (item.details.details.trim().isNotEmpty)
                              'Details: ${item.details.details}',
                            if (item.scheduledFor != null)
                              'Scheduled: ${formatBookingDate(item.scheduledFor)}',
                            if (item.location?.trim().isNotEmpty == true)
                              'Location: ${item.location}',
                            if (item.amountPaise > 0)
                              'Price: ₹${(item.amountPaise / 100).toStringAsFixed(2)}',
                          ].join('\n'),
                        )
                    else
                      for (final service in booking.services)
                        AppListRow(
                          leading: const Icon(Icons.local_shipping_outlined),
                          title: BookingServiceForm.forService(
                            service.serviceId,
                          ).serviceName,
                          subtitle: [
                            if (service.quantity.trim().isNotEmpty)
                              'Quantity/capacity: ${service.quantity}',
                            if (service.waterType?.trim().isNotEmpty == true)
                              'Water type: ${service.waterType}',
                            if (service.tankerCount?.trim().isNotEmpty == true)
                              'Tanker count: ${service.tankerCount}',
                            if (service.preferredTime?.trim().isNotEmpty ==
                                true)
                              'Preferred time: ${service.preferredTime}',
                            if (service.details.trim().isNotEmpty)
                              'Details: ${service.details}',
                          ].join('\n'),
                        ),
                    if (AuthFeatureFlags.multiServiceOrders)
                      for (final fulfilment in booking.fulfilments)
                        AppListRow(
                          leading: const Icon(Icons.local_shipping_outlined),
                          title:
                              'Fulfilment · ${fulfilment.status.replaceAll('_', ' ')}',
                          subtitle: [
                            if (fulfilment.vendorName?.trim().isNotEmpty ==
                                true)
                              'Vendor: ${fulfilment.vendorName}',
                            '${fulfilment.itemIds.length} service${fulfilment.itemIds.length == 1 ? '' : 's'}',
                            if (fulfilment.scheduledFor != null)
                              'Scheduled: ${formatBookingDate(fulfilment.scheduledFor)}',
                            if (fulfilment.location?.trim().isNotEmpty == true)
                              'Location: ${fulfilment.location}',
                          ].join('\n'),
                        ),
                    AppListRow(
                      leading: const Icon(Icons.water_drop_outlined),
                      title: 'Capacity',
                      subtitle: booking.capacity.isEmpty
                          ? 'Not specified'
                          : '${booking.capacity} litres',
                    ),
                  ]),
                ),
                const SizedBox(height: AppSpace.xl),
                Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.sm,
                  children: [
                    if (changesAllowed)
                      SecondaryButton(
                        label: 'Reschedule',
                        icon: Icons.event_repeat_outlined,
                        expand: false,
                        onPressed: () => _reschedule(context, ref),
                      ),
                    if (canCancel)
                      SecondaryButton(
                        label: _cancelling ? 'Cancelling…' : 'Cancel',
                        icon: Icons.cancel_outlined,
                        expand: false,
                        onPressed: _cancelling ? null : () => _cancel(ref),
                      ),
                    if (canBookAgain)
                      PrimaryButton(
                        label: 'Book again',
                        icon: Icons.replay_outlined,
                        expand: false,
                        onPressed: () => widget.onBookAgain!(booking),
                      ),
                  ],
                ),
                if (booking.normalizedPaymentStatus == 'cod' &&
                    _payOnlineStatuses.contains(currentStatus)) ...[
                  const SizedBox(height: AppSpace.md),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final action = PrimaryButton(
                        label: _payingOnline
                            ? 'Processing payment…'
                            : 'Pay online now',
                        icon: Icons.credit_card_outlined,
                        expand: false,
                        onPressed: _payingOnline
                            ? null
                            : () => _payOnlineNow(
                                context,
                                ref,
                                switchFromCod: true,
                              ),
                      );
                      final prompt = const Text('Want to pay online');
                      if (constraints.maxWidth < 600) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            prompt,
                            const SizedBox(height: AppSpace.sm),
                            action,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: prompt),
                          action,
                        ],
                      );
                    },
                  ),
                ],
                if (currentStatus == 'arrived') ...[
                  const SizedBox(height: AppSpace.md),
                  PrimaryButton(
                    label: 'Request delivery OTP',
                    icon: Icons.password_outlined,
                    onPressed: () => _requestOtp(context, ref),
                  ),
                ],
                if (currentStatus == 'delivered') ...[
                  const SizedBox(height: AppSpace.md),
                  PrimaryButton(
                    label: 'Rate delivery',
                    icon: Icons.star_outline,
                    onPressed: () {
                      if (AuthFeatureFlags.newUiEnabled) {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                DeliveredRatingScreen(booking: booking),
                          ),
                        );
                      } else {
                        _rate(context, ref);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get _multiServiceOrderId => booking.orderId ?? booking.id;

  Future<void> _cancelMultiServiceItem(
    BuildContext context,
    WidgetRef ref,
    BookingOrderItem item,
  ) async {
    setState(() => _multiServiceActionPending = true);
    try {
      await ref
          .read(apiProvider)
          .cancelMultiServiceOrderItem(
            orderId: _multiServiceOrderId,
            itemId: item.id,
          );
      ref.invalidate(bookingsProvider);
      if (context.mounted) {
        showAppSnack(
          context,
          '${item.serviceName} was cancelled.',
          variant: AppSnackVariant.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnack(
          context,
          'Could not cancel this service: ${friendlyError(error)}',
          variant: AppSnackVariant.error,
        );
      }
    } finally {
      if (mounted) setState(() => _multiServiceActionPending = false);
    }
  }

  Future<void> _requestMultiServiceDeliveryOtp(
    BuildContext context,
    WidgetRef ref,
    BookingFulfilment fulfilment,
  ) async {
    setState(() => _multiServiceActionPending = true);
    try {
      final result = await ref
          .read(apiProvider)
          .requestMultiServiceDeliveryOtp(
            orderId: _multiServiceOrderId,
            fulfilmentId: fulfilment.id,
          );
      if (context.mounted) {
        showAppSnack(
          context,
          (result['message'] ?? 'Delivery OTP sent to your registered phone.')
              .toString(),
          variant: AppSnackVariant.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnack(
          context,
          'Could not request the delivery OTP: ${friendlyError(error)}',
          variant: AppSnackVariant.error,
        );
      }
    } finally {
      if (mounted) setState(() => _multiServiceActionPending = false);
    }
  }

  Future<void> _rateMultiServiceFulfilment(
    BuildContext context,
    WidgetRef ref,
    BookingFulfilment fulfilment,
  ) async {
    final rating = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rate this service'),
        content: const Text('How was this service?'),
        actions: [
          for (var value = 1; value <= 5; value++)
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, value),
              child: Text('$value ★'),
            ),
        ],
      ),
    );
    if (rating == null || !context.mounted) return;
    setState(() => _multiServiceActionPending = true);
    try {
      await ref
          .read(apiProvider)
          .rateMultiServiceFulfilment(
            fulfilmentId: fulfilment.id,
            rating: rating,
          );
      if (context.mounted) {
        showAppSnack(
          context,
          'Thanks for rating this service.',
          variant: AppSnackVariant.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnack(
          context,
          'Could not submit your rating: ${friendlyError(error)}',
          variant: AppSnackVariant.error,
        );
      }
    } finally {
      if (mounted) setState(() => _multiServiceActionPending = false);
    }
  }

  Future<void> _payOnlineNow(
    BuildContext context,
    WidgetRef ref, {
    required bool switchFromCod,
  }) async {
    final controller = ref.read(appControllerProvider);
    final flow = OnlinePaymentFlow(
      api: controller.api,
      checkout: RazorpayPaymentCheckout(),
    );
    final description = 'Booking ${booking.reference}';
    final email = controller.user?.email?.trim();
    Future<OnlinePaymentOutcome> startPayment() {
      final arguments = (
        bookingId: booking.id,
        name: 'Urban Tanker',
        description: description,
        contact: booking.customerPhone,
        email: email == null || email.isEmpty ? null : email,
      );
      return switchFromCod
          ? flow.payAfterCodSwitch(
              bookingId: arguments.bookingId,
              name: arguments.name,
              description: arguments.description,
              contact: arguments.contact,
              email: arguments.email,
            )
          : flow.pay(
              bookingId: arguments.bookingId,
              name: arguments.name,
              description: arguments.description,
              contact: arguments.contact,
              email: arguments.email,
            );
    }

    setState(() => _payingOnline = true);

    var outcome = await startPayment();
    while (true) {
      switch (outcome.status) {
        case OnlinePaymentStatus.paid:
          if (mounted) setState(() => _payingOnline = false);
          _onPaymentSettled();
          if (context.mounted) {
            showAppSnack(
              context,
              switchFromCod
                  ? 'Payment received. The vendor and driver have been told not to collect cash.'
                  : 'Payment received successfully.',
              variant: AppSnackVariant.success,
            );
          }
          return;
        case OnlinePaymentStatus.verificationPending:
          final retry =
              context.mounted &&
              await showAppConfirmDialog(
                context,
                title: 'Payment confirmation pending',
                message: outcome.message ?? 'Please retry confirmation.',
                confirmLabel: 'Retry confirmation',
                cancelLabel: 'Later',
              );
          if (!retry || outcome.pendingSuccess == null) {
            if (mounted) setState(() => _payingOnline = false);
            _onPaymentSettled();
            return;
          }
          outcome = await flow.confirm(outcome.pendingSuccess!);
        case OnlinePaymentStatus.cancelled:
        case OnlinePaymentStatus.failed:
          final message =
              outcome.message ??
              'Your booking is still cash on delivery. You can try again.';
          final retry = !context.mounted
              ? false
              : AuthFeatureFlags.newUiEnabled
              ? await Navigator.of(context).push<bool>(
                      MaterialPageRoute<bool>(
                        builder: (_) => PaymentFailureScreen(message: message),
                      ),
                    ) ??
                    false
              : await showAppConfirmDialog(
                  context,
                  title: 'Payment not completed',
                  message: message,
                  confirmLabel: 'Try again',
                  cancelLabel: 'Keep cash on delivery',
                );
          if (!retry) {
            if (mounted) setState(() => _payingOnline = false);
            _onPaymentSettled();
            return;
          }
          outcome = await startPayment();
      }
    }
  }

  void _onPaymentSettled() {
    ref.invalidate(bookingsProvider);
    ref.invalidate(bookingTrackingProvider(widget.booking.id));
    _refreshReceipt();
  }

  Future<void> _cancel(WidgetRef ref) async {
    if (_cancelling) return;
    final reason = AuthFeatureFlags.newUiEnabled
        ? await showCancelBookingReasonSheet(context)
        : null;
    if (!mounted) return;
    if (!AuthFeatureFlags.newUiEnabled) {
      final confirmed = await showAppConfirmDialog(
        context,
        title: 'Cancel booking?',
        message:
            'Cancel this booking? You can only cancel it before the '
            'vendor accepts.',
        confirmLabel: 'Cancel booking',
        cancelLabel: 'Keep',
        destructive: true,
      );
      if (!confirmed) return;
    } else if (reason == null) {
      return;
    }
    if (!mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref
          .read(appControllerProvider)
          .api
          .cancelBooking(booking.id, reason: reason);
      ref.invalidate(bookingsProvider);
      ref.invalidate(bookingTrackingProvider(booking.id));
      if (!mounted) return;
      if (AuthFeatureFlags.newUiEnabled && reason != null) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) =>
                OrderCancelledScreen(booking: booking, reason: reason),
          ),
        );
      } else {
        Navigator.pop(context);
      }
    } catch (error) {
      if (!mounted) return;
      showAppSnack(
        context,
        friendlyError(error),
        variant: AppSnackVariant.error,
      );
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  Future<void> _reschedule(BuildContext context, WidgetRef ref) async {
    final selected = await showDatePicker(
      context: context,
      firstDate: DateTime.now().add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      initialDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (selected == null || !context.mounted) return;
    try {
      await ref
          .read(appControllerProvider)
          .api
          .rescheduleBooking(
            booking.id,
            DateTime(selected.year, selected.month, selected.day, 9),
          );
      ref.invalidate(bookingsProvider);
      if (context.mounted) Navigator.pop(context);
    } catch (error) {
      if (context.mounted) {
        showAppSnack(
          context,
          friendlyError(error),
          variant: AppSnackVariant.error,
        );
      }
    }
  }

  Future<void> _requestOtp(BuildContext context, WidgetRef ref) async {
    try {
      final deliveryOtp = await ref
          .read(appControllerProvider)
          .api
          .requestDeliveryOtp(booking.id);
      if (context.mounted) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AppDialog(
            title: 'Delivery OTP',
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Booking ${booking.reference}'),
                const SizedBox(height: AppSpace.md),
                SelectableText(
                  deliveryOtp.otp,
                  textAlign: TextAlign.center,
                  style: Theme.of(dialogContext).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 8),
                ),
                const SizedBox(height: AppSpace.md),
                Text(
                  '${deliveryOtp.smsSent ? '' : 'SMS was not sent. '}'
                  'Share this code with the vendor to confirm delivery. '
                  'It expires at ${deliveryOtp.expiresAt.toLocal()}.',
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnack(
          context,
          friendlyError(error),
          variant: AppSnackVariant.error,
        );
      }
    }
  }

  Future<void> _rate(BuildContext context, WidgetRef ref) async {
    var rating = 5;
    final review = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AppDialog(
          title: 'Rate delivery',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButton<int>(
                value: rating,
                items: [1, 2, 3, 4, 5]
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: Text('$value stars'),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => rating = value ?? 5),
              ),
              TextField(
                controller: review,
                decoration: const InputDecoration(
                  labelText: 'Review (optional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    if (submitted != true || !context.mounted) {
      review.dispose();
      return;
    }
    try {
      await ref
          .read(appControllerProvider)
          .api
          .rateBooking(
            booking.id,
            rating: rating,
            review: review.text.trim().isEmpty ? null : review.text.trim(),
          );
      if (context.mounted) {
        showAppSnack(
          context,
          'Thank you for rating the delivery.',
          variant: AppSnackVariant.success,
        );
      }
    } catch (error) {
      if (context.mounted) {
        showAppSnack(
          context,
          friendlyError(error),
          variant: AppSnackVariant.error,
        );
      }
    } finally {
      review.dispose();
    }
  }
}

/// Gradient header behind the collapsing app bar. Shows the status and the
/// delivery place.
/// Payment detail under the booking's payment status: amount, method and
/// paid time once Razorpay has captured the payment, plus a manual check for
/// online payments that are not yet confirmed (for example, when the app was
/// closed mid-checkout).
class PaymentReceiptSection extends StatelessWidget {
  const PaymentReceiptSection({
    super.key,
    required this.future,
    required this.showCheckAction,
    required this.canPayOnline,
    required this.isPayingOnline,
    required this.onCheck,
    required this.onPayOnline,
  });

  final Future<PaymentReceipt?>? future;
  final bool showCheckAction;
  final bool canPayOnline;
  final bool isPayingOnline;
  final VoidCallback onCheck;
  final VoidCallback onPayOnline;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PaymentReceipt?>(
      future: future,
      builder: (context, snapshot) {
        final receipt = snapshot.connectionState == ConnectionState.done
            ? snapshot.data
            : null;
        final paidReceipt = receipt != null && receipt.isPaid ? receipt : null;
        final paidAt = paidReceipt?.capturedAt;
        final isPaid = paidReceipt != null;
        final paymentPending = receipt?.status == 'pending';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (paidReceipt != null) ...[
              AppListRow(
                leading: const Icon(Icons.receipt_long_outlined),
                title: 'Amount paid',
                trailing: AmountText(
                  _formatRupees(paidReceipt.amountPaise / 100),
                ),
              ),
              AppListRow(
                leading: const Icon(Icons.credit_card_outlined),
                title: 'Paid via',
                subtitle: paidReceipt.methodLabel,
              ),
              if (paidAt != null)
                AppListRow(
                  leading: const Icon(Icons.schedule_outlined),
                  title: 'Paid at',
                  subtitle: _formatPaidAt(paidAt),
                ),
            ] else if (snapshot.hasError) ...[
              const AppListRow(
                leading: Icon(Icons.error_outline),
                title: 'Payment status could not be loaded',
                subtitle: 'Check the status again before retrying payment.',
              ),
            ] else if (paymentPending) ...[
              const AppListRow(
                leading: Icon(Icons.hourglass_top_outlined),
                title: 'Payment confirmation is pending',
                subtitle:
                    'Check the status again before making another payment.',
              ),
            ] else if (receipt != null) ...[
              AppListRow(
                leading: const Icon(Icons.info_outline),
                title: 'Payment ${bookingPaymentLabel(receipt.status)}',
              ),
            ],
            if (showCheckAction && !isPaid)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: SecondaryButton(
                  label: 'Check payment status',
                  icon: Icons.refresh_outlined,
                  expand: false,
                  onPressed: snapshot.connectionState == ConnectionState.waiting
                      ? null
                      : onCheck,
                ),
              ),
            if (canPayOnline &&
                !isPaid &&
                !paymentPending &&
                !snapshot.hasError &&
                snapshot.connectionState == ConnectionState.done)
              Padding(
                padding: const EdgeInsets.only(top: AppSpace.sm),
                child: PrimaryButton(
                  label: isPayingOnline
                      ? 'Processing payment…'
                      : 'Pay online now',
                  icon: Icons.credit_card_outlined,
                  onPressed: isPayingOnline ? null : onPayOnline,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BookingDetailItem extends StatelessWidget {
  const _BookingDetailItem({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelSmall),
        const SizedBox(height: AppSpace.xs),
        Text(value, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

String _formatRupees(double value) => '₹${value.toStringAsFixed(2)}';

String _formatPaidAt(DateTime value) {
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} '
      '${two(local.hour)}:${two(local.minute)}';
}

class _Header extends StatelessWidget {
  const _Header({
    required this.location,
    required this.status,
    required this.liveConnected,
  });

  final String location;
  final String status;
  final bool liveConnected;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(gradient: colors.heroGradient),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.xl,
          AppSpace.trackingHeaderTop,
          AppSpace.xl,
          AppSpace.trackingHeaderBottom,
        ),
        child: Align(
          alignment: AlignmentDirectional.bottomStart,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(child: BookingStatusChip(status: status)),
                  const SizedBox(width: AppSpace.sm),
                  Text(
                    liveConnected ? 'Live' : 'Auto-refresh',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onHero,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                location,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onHero,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveTrackingSection extends StatelessWidget {
  const _LiveTrackingSection({
    required this.tracking,
    required this.liveUpdatesError,
    required this.onRetry,
  });

  final AsyncValue<TrackingSnapshot> tracking;
  final String? liveUpdatesError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionTitle('Live tracking'),
        if (liveUpdatesError != null) ...[
          Text(
            'Live updates unavailable; checking periodically.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        tracking.when(
          loading: () => const SkeletonBox(height: 88, radius: AppRadius.card),
          error: (error, _) => SurfaceCard(
            child: AppStateInline.error(
              error: error,
              message:
                  error is ApiException && error.code == 'APP_UPDATE_REQUIRED'
                  ? error.message
                  : 'Live tracking is temporarily unavailable.',
              onRetry: onRetry,
            ),
          ),
          data: (snapshot) => _TrackingCard(
            snapshot: snapshot,
            tone: snapshot.trackingAvailable ? colors.success : colors.neutral,
          ),
        ),
      ],
    );
  }
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({required this.snapshot, required this.tone});

  final TrackingSnapshot snapshot;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: AppListRow(
        leading: Icon(
          snapshot.trackingAvailable
              ? Icons.location_on_outlined
              : Icons.location_searching_outlined,
          color: tone.fg,
        ),
        title: snapshot.locationSource == 'registered'
            ? 'Registered driver location'
            : snapshot.trackingAvailable
            ? 'Vendor location available'
            : 'Waiting for vendor location',
        subtitle: [
          if (snapshot.driver != null) 'Driver: ${snapshot.driver}',
          if (snapshot.vehicle != null) 'Vehicle: ${snapshot.vehicle}',
          if (snapshot.locationSource == 'registered')
            'This is a fixed pin, not live GPS. Live location appears when shared.',
          if (snapshot.latitude != null && snapshot.longitude != null)
            'Location: ${snapshot.latitude!.toStringAsFixed(5)}, '
                '${snapshot.longitude!.toStringAsFixed(5)}',
          if (snapshot.accuracy != null)
            'Accuracy: ${snapshot.accuracy!.round()} m',
          if (snapshot.recordedAt != null)
            'Updated: ${formatBookingDate(snapshot.recordedAt)}',
        ].join('\n'),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.sm),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, required this.tone});

  final IconData icon;
  final String text;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.bg,
        borderRadius: AppRadius.cardBorder,
        border: Border.all(color: tone.border),
      ),
      child: Padding(
        padding: AppPageInsets.card,
        child: Row(
          children: [
            Icon(icon, color: tone.fg),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Text(
                text,
                style: TextStyle(color: tone.fg, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rows separated by hairline dividers, inside a surface card.
class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < rows.length; i++) ...[
        if (i > 0) const Divider(height: 1),
        rows[i],
      ],
    ],
  );
}
