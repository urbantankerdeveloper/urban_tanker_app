import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../../core/config/app_config.dart';
import '../../../../core/maps/app_map.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/session_token_store.dart';
import '../../../../core/theme/app_colors.dart';
import '../../booking/domain/customer_repository.dart';
import '../../booking/domain/customer_service.dart';
import '../../booking/presentation/customer_repository_provider.dart';

class CustomerTrackingScreen extends ConsumerStatefulWidget {
  const CustomerTrackingScreen({
    required this.bookingId,
    this.reference,
    super.key,
  });

  final String bookingId;
  final String? reference;

  @override
  ConsumerState<CustomerTrackingScreen> createState() =>
      _CustomerTrackingScreenState();
}

class _CustomerTrackingScreenState
    extends ConsumerState<CustomerTrackingScreen> {
  static const _statuses = [
    'pending_vendor',
    'vendor_assigned',
    'accepted',
    'en_route',
    'arrived',
    'delivered',
  ];

  final _mapController = AppMapController();
  final _reviewController = TextEditingController();
  late final Future<String> _mapStyle;
  Timer? _refreshTimer;
  io.Socket? _socket;
  CustomerTracking? _tracking;
  String? _deliveryOtp;
  String? _error;
  int _rating = 0;
  bool _loading = true;
  bool _fetching = false;
  bool _requestingOtp = false;
  bool _submittingRating = false;
  bool _otpHidden = false;
  bool _trackingEnded = false;

  @override
  void initState() {
    super.initState();
    _mapStyle = rootBundle.loadString('assets/map_style.json');
    unawaited(_refreshTracking());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_refreshTracking()),
    );
    unawaited(_connectLiveUpdates());
  }

  @override
  void dispose() {
    _stopLiveUpdates();
    _reviewController.dispose();
    super.dispose();
  }

  void _stopLiveUpdates() {
    _trackingEnded = true;
    _refreshTimer?.cancel();
    _refreshTimer = null;
    final socket = _socket;
    _socket = null;
    if (socket == null) return;
    if (socket.connected) socket.emit('booking:leave', widget.bookingId);
    socket
      ..off('booking.updated')
      ..off('booking.location.updated')
      ..disconnect()
      ..dispose();
  }

  Future<void> _connectLiveUpdates() async {
    if (_trackingEnded) return;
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
      ..onConnect((_) {
        socket.emit('booking:join', widget.bookingId);
      })
      ..on('booking.updated', (_) => unawaited(_refreshTracking()))
      ..on('booking.location.updated', (_) => unawaited(_refreshTracking()))
      ..onConnectError((_) {
        debugPrint('Customer tracking realtime connection failed.');
      })
      ..connect();
  }

  Future<void> _refreshTracking() async {
    if (_fetching || _trackingEnded) return;
    _fetching = true;
    try {
      final tracking = await ref
          .read(customerRepositoryProvider)
          .getTracking(widget.bookingId);
      if (!mounted) return;
      setState(() {
        _tracking = tracking;
        _error = null;
        _loading = false;
      });
      if (tracking.status == 'delivered' || tracking.status == 'cancelled') {
        _stopLiveUpdates();
      }
      await _moveMap(tracking);
    } on CustomerRequestException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on FormatException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } finally {
      _fetching = false;
    }
  }

  Future<void> _moveMap(CustomerTracking tracking) async {
    if (!{'en_route', 'arrived'}.contains(tracking.status) ||
        !tracking.trackingAvailable ||
        tracking.latitude == null ||
        tracking.longitude == null) {
      return;
    }
    await _mapController.moveTo(
      AppMapPoint(tracking.latitude!, tracking.longitude!),
    );
  }

  Future<void> _requestOtp() async {
    setState(() {
      _requestingOtp = true;
      _error = null;
    });
    try {
      final code = await ref
          .read(customerRepositoryProvider)
          .requestDeliveryOtp(widget.bookingId);
      if (mounted) {
        setState(() {
          _deliveryOtp = code;
          _otpHidden = false;
        });
      }
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _requestingOtp = false);
    }
  }

  Future<void> _submitRating() async {
    if (_rating == 0) {
      setState(() => _error = 'Choose a rating before submitting.');
      return;
    }
    setState(() {
      _submittingRating = true;
      _error = null;
    });
    try {
      await ref
          .read(customerRepositoryProvider)
          .submitRating(
            bookingId: widget.bookingId,
            rating: _rating,
            review: _reviewController.text,
          );
      if (mounted) {
        setState(() => _error = 'Thank you for rating your delivery.');
      }
    } on CustomerRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submittingRating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tracking = _tracking;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Back',
        ),
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(
            widget.reference == null || widget.reference!.isEmpty
                ? 'Tracking'
                : widget.reference!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSecondaryContainer,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Help',
            onPressed: () => _showSupport(context),
            icon: const Icon(Icons.info_outline_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : tracking == null
          ? _TrackingError(message: _error, onRetry: _refreshTracking)
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                if (tracking.driverAssigned &&
                    {'en_route', 'arrived'}.contains(tracking.status))
                  SizedBox(
                    height: 300,
                    child: FutureBuilder<String>(
                      future: _mapStyle,
                      builder: (context, snapshot) {
                        final hasDriverLocation =
                            tracking.trackingAvailable &&
                            tracking.latitude != null &&
                            tracking.longitude != null;
                        final hasCustomerLocation =
                            tracking.customerLatitude != null &&
                            tracking.customerLongitude != null;
                        if (!hasDriverLocation && !hasCustomerLocation) {
                          return const _TrackingMapMessage();
                        }
                        final target = hasDriverLocation
                            ? AppMapPoint(
                                tracking.latitude!,
                                tracking.longitude!,
                              )
                            : AppMapPoint(
                                tracking.customerLatitude!,
                                tracking.customerLongitude!,
                              );
                      final markers = <AppMapMarker>[];
                        if (hasDriverLocation) {
                          markers.add(
                            AppMapMarker(
                              id: 'delivery-partner',
                              point: AppMapPoint(
                                tracking.latitude!,
                                tracking.longitude!,
                              ),
                              color: AppColors.aqua,
                              title: tracking.driver ?? 'Delivery partner',
                              subtitle: tracking.vehicle,
                            ),
                          );
                        }
                        if (hasCustomerLocation) {
                          markers.add(
                            AppMapMarker(
                              id: 'delivery-site',
                              point: AppMapPoint(
                                tracking.customerLatitude!,
                                tracking.customerLongitude!,
                              ),
                              color: AppColors.teal700,
                              title: 'Delivery site',
                            ),
                          );
                        }
                        return AppMap(
                          provider: AppMapProvider.google,
                          showMapSwitch: true,
                          initialCamera: AppMapCamera(
                            center: target,
                            zoom: hasDriverLocation ? 14 : 11,
                          ),
                          controller: _mapController,
                          style: snapshot.data,
                          markers: markers,
                        );
                      },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _StatusHeader(tracking: tracking),
                      const SizedBox(height: 18),
                      _ProgressTimeline(status: tracking.status),
                      const SizedBox(height: 20),
                      if (tracking.driverAssigned &&
                          !{'delivered', 'cancelled'}.contains(tracking.status))
                        _DriverCard(tracking: tracking),
                      if (tracking.status == 'arrived') ...[
                        const SizedBox(height: 18),
                        _DeliveryOtpCard(
                          code: _deliveryOtp,
                          isLoading: _requestingOtp,
                          onRequest: _requestOtp,
                          isHidden: _otpHidden,
                          onToggleHidden: () =>
                              setState(() => _otpHidden = !_otpHidden),
                        ),
                      ],
                      if (tracking.status == 'delivered') ...[
                        const SizedBox(height: 20),
                        _RatingForm(
                          rating: _rating,
                          controller: _reviewController,
                          isSubmitting: _submittingRating,
                          onRatingChanged: (rating) =>
                              setState(() => _rating = rating),
                          onSubmit: _submitRating,
                        ),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: _error!.startsWith('Thank you')
                                ? AppColors.teal700
                                : AppColors.coralStrong,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      _InvoiceCard(reference: widget.reference),
                    ],
                  ),
                ),
              ],
            ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _showReschedule(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: AppColors.lineStrong),
                  ),
                  child: const Text('Reschedule'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => _showSupport(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  icon: const Icon(Icons.support_agent_rounded),
                  label: const Text('Need help'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showReschedule(BuildContext context) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
    );
    if (selected == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (time == null || !context.mounted) return;
    final scheduledFor = DateTime(
      selected.year,
      selected.month,
      selected.day,
      time.hour,
      time.minute,
    );
    try {
      await ref
          .read(customerRepositoryProvider)
          .rescheduleBooking(
            bookingId: widget.bookingId,
            scheduledFor: scheduledFor,
          );
      if (!context.mounted) return;
      setState(() => _error = 'Booking rescheduled successfully.');
      await _refreshTracking();
    } on CustomerRequestException catch (error) {
      if (context.mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _showSupport(BuildContext context) async {
    final subjectController = TextEditingController();
    final messageController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Contact support'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subjectController,
                decoration: const InputDecoration(labelText: 'Subject'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: messageController,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Describe the issue',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (submitted != true || !context.mounted) return;
    if (subjectController.text.trim().isEmpty ||
        messageController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a subject and issue description.')),
      );
      return;
    }
    try {
      await ref
          .read(apiClientProvider)
          .dio
          .post<Object?>(
            '/support/requests',
            data: {
              'subject': subjectController.text.trim(),
              'message': messageController.text.trim(),
              'orderId': widget.bookingId,
              'source': 'mobile_app',
            },
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Support request submitted.')),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to submit your request. Please try again.'),
          ),
        );
      }
    } finally {
      subjectController.dispose();
      messageController.dispose();
    }
  }
}

class _StatusHeader extends StatelessWidget {
  const _StatusHeader({required this.tracking});

  final CustomerTracking tracking;

  @override
  Widget build(BuildContext context) {
    final status = switch (tracking.status) {
      'pending_vendor' => 'Finding a vendor',
      'vendor_assigned' => 'Vendor assigned',
      'accepted' => 'Order accepted',
      'en_route' => 'On the way',
      'arrived' => 'Your tanker has arrived',
      'delivered' => 'Delivery completed',
      'cancelled' => 'Order cancelled',
      _ => 'Order status',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          status,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Updates refresh automatically.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _ProgressTimeline extends StatelessWidget {
  const _ProgressTimeline({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final currentIndex = _CustomerTrackingScreenState._statuses.indexOf(status);
    final labels = [
      'Requested',
      'Assigned',
      'Accepted',
      'On the way',
      'Arrived',
      'Delivered',
    ];
    return Column(
      children: List.generate(labels.length, (index) {
        final complete = currentIndex >= index;
        return Row(
          children: [
            Column(
              children: [
                Icon(
                  complete ? Icons.check_circle : Icons.circle_outlined,
                  size: 19,
                  color: complete ? AppColors.aqua : AppColors.line,
                ),
                if (index < labels.length - 1)
                  Container(
                    width: 2,
                    height: 20,
                    color: complete ? AppColors.teal200 : AppColors.line,
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Text(
              labels[index],
              style: TextStyle(
                color: complete
                    ? Theme.of(context).colorScheme.onSurface
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: complete ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _DriverCard extends StatelessWidget {
  const _DriverCard({required this.tracking});

  final CustomerTracking tracking;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.surface,
            child: Icon(
              Icons.person_outline,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tracking.driver ?? 'Delivery partner',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (tracking.vehicle != null)
                  Text(
                    tracking.vehicle!,
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontFamily: 'IBMPlexMono',
                    ),
                  ),
                if (tracking.driverPhone != null)
                  Text(
                    tracking.driverPhone!,
                    style: const TextStyle(color: AppColors.muted),
                  ),
                if (tracking.eta != null)
                  Text(
                    'ETA: ${_formatEta(tracking.eta)}',
                    style: const TextStyle(color: AppColors.muted),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Call',
            onPressed: null,
            icon: const Icon(Icons.call_outlined, color: AppColors.primary),
          ),
          IconButton(
            tooltip: 'Message',
            onPressed: null,
            icon: const Icon(
              Icons.chat_bubble_outline,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryOtpCard extends StatefulWidget {
  const _DeliveryOtpCard({
    required this.code,
    required this.isLoading,
    required this.onRequest,
    required this.isHidden,
    required this.onToggleHidden,
  });

  final String? code;
  final bool isLoading;
  final VoidCallback onRequest;
  final bool isHidden;
  final VoidCallback onToggleHidden;

  @override
  State<_DeliveryOtpCard> createState() => _DeliveryOtpCardState();
}

class _DeliveryOtpCardState extends State<_DeliveryOtpCard> {
  Timer? _timer;
  int _secondsRemaining = 300;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _DeliveryOtpCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code) {
      _secondsRemaining = 300;
      _syncTimer();
    }
  }

  void _syncTimer() {
    _timer?.cancel();
    if (widget.code == null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _secondsRemaining == 0) {
        _timer?.cancel();
        return;
      }
      setState(() => _secondsRemaining--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.teal100),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Delivery verification',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            widget.code == null
                ? 'Request your one-time code and share it only when the delivery is complete.'
                : 'Share this one-time code with your delivery partner after checking the delivery.',
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (widget.code == null)
            OutlinedButton(
              onPressed: widget.isLoading ? null : widget.onRequest,
              child: Text(
                widget.isLoading ? 'Requesting…' : 'Get delivery OTP',
              ),
            )
          else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(
                widget.isHidden ? '••••' : widget.code!,
                style: const TextStyle(
                  color: AppColors.white,
                  fontFamily: 'IBMPlexMono',
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 8,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                TextButton.icon(
                  onPressed: widget.onToggleHidden,
                  icon: Icon(
                    widget.isHidden
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                  label: Text(widget.isHidden ? 'Show OTP' : 'Hide OTP'),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: widget.code!)),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copy'),
                ),
                TextButton(
                  onPressed: _secondsRemaining == 0 ? widget.onRequest : null,
                  child: Text(
                    _secondsRemaining == 0
                        ? 'Resend'
                        : 'Resend in ${_secondsRemaining ~/ 60}:${(_secondsRemaining % 60).toString().padLeft(2, '0')}',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({required this.reference});

  final String? reference;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invoice',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Available in My bookings',
                  style: TextStyle(color: AppColors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          if (reference != null && reference!.isNotEmpty)
            Text(
              reference!,
              style: const TextStyle(
                color: AppColors.teal700,
                fontFamily: 'IBMPlexMono',
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }
}

class _RatingForm extends StatelessWidget {
  const _RatingForm({
    required this.rating,
    required this.controller,
    required this.isSubmitting,
    required this.onRatingChanged,
    required this.onSubmit,
  });

  final int rating;
  final TextEditingController controller;
  final bool isSubmitting;
  final ValueChanged<int> onRatingChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Rate your delivery',
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Row(
          children: List.generate(
            5,
            (index) => IconButton(
              onPressed: () => onRatingChanged(index + 1),
              icon: Icon(
                index < rating
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: AppColors.yellow,
              ),
            ),
          ),
        ),
        TextField(
          controller: controller,
          maxLength: 1000,
          decoration: const InputDecoration(labelText: 'Review (optional)'),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: isSubmitting ? null : onSubmit,
          child: Text(isSubmitting ? 'Submitting…' : 'Submit rating'),
        ),
      ],
    );
  }
}

class _TrackingMapMessage extends StatelessWidget {
  const _TrackingMapMessage();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.teal50,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Waiting for the delivery partner\'s live location.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      ),
    );
  }
}

String _formatEta(String? value) {
  if (value == null || value.isEmpty) return 'To be confirmed';
  final date = DateTime.tryParse(value);
  return date == null
      ? value
      : DateFormat('EEE, d MMM, h:mm a').format(date.toLocal());
}

class _TrackingError extends StatelessWidget {
  const _TrackingError({required this.message, required this.onRetry});

  final String? message;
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
              message ?? 'Tracking details could not be loaded.',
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
