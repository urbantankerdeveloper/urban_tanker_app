import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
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

  final _mapController = Completer<GoogleMapController>();
  final _reviewController = TextEditingController();
  late final Future<String> _mapStyle;
  Timer? _refreshTimer;
  CustomerTracking? _tracking;
  String? _deliveryOtp;
  String? _error;
  int _rating = 0;
  bool _loading = true;
  bool _fetching = false;
  bool _requestingOtp = false;
  bool _submittingRating = false;

  @override
  void initState() {
    super.initState();
    _mapStyle = rootBundle.loadString('assets/map_style.json');
    unawaited(_refreshTracking());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(_refreshTracking()),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _refreshTracking() async {
    if (_fetching) return;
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
    if (!tracking.trackingAvailable ||
        tracking.latitude == null ||
        tracking.longitude == null ||
        !_mapController.isCompleted) {
      return;
    }
    final controller = await _mapController.future;
    await controller.animateCamera(
      CameraUpdate.newLatLng(LatLng(tracking.latitude!, tracking.longitude!)),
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
      if (mounted) setState(() => _deliveryOtp = code);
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
    final config = ref.watch(appConfigProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.reference == null || widget.reference!.isEmpty
              ? 'Track delivery'
              : 'Order ${widget.reference}',
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh tracking',
            onPressed: _refreshTracking,
            icon: const Icon(Icons.refresh_rounded),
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
                SizedBox(
                  height: 300,
                  child: FutureBuilder<String>(
                    future: _mapStyle,
                    builder: (context, snapshot) {
                      if (config.googleMapsApiKey.isEmpty ||
                          !snapshot.hasData) {
                        return const _TrackingMapMessage();
                      }
                      final target =
                          tracking.trackingAvailable &&
                              tracking.latitude != null &&
                              tracking.longitude != null
                          ? LatLng(tracking.latitude!, tracking.longitude!)
                          : tracking.customerLatitude != null &&
                                tracking.customerLongitude != null
                          ? LatLng(
                              tracking.customerLatitude!,
                              tracking.customerLongitude!,
                            )
                          : const LatLng(20.5937, 78.9629);
                      final markers = <Marker>{};
                      if (tracking.trackingAvailable &&
                          tracking.latitude != null &&
                          tracking.longitude != null) {
                        markers.add(
                          Marker(
                            markerId: const MarkerId('delivery-partner'),
                            position: LatLng(
                              tracking.latitude!,
                              tracking.longitude!,
                            ),
                            icon: BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueAzure,
                            ),
                            infoWindow: InfoWindow(
                              title: tracking.driver ?? 'Delivery partner',
                              snippet: tracking.vehicle,
                            ),
                          ),
                        );
                      }
                      if (tracking.customerLatitude != null &&
                          tracking.customerLongitude != null) {
                        markers.add(
                          Marker(
                            markerId: const MarkerId('delivery-site'),
                            position: LatLng(
                              tracking.customerLatitude!,
                              tracking.customerLongitude!,
                            ),
                            icon: BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueGreen,
                            ),
                            infoWindow: const InfoWindow(
                              title: 'Delivery site',
                            ),
                          ),
                        );
                      }
                      return GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: target,
                          zoom: tracking.trackingAvailable ? 14 : 11,
                        ),
                        style: snapshot.data,
                        markers: markers,
                        myLocationButtonEnabled: false,
                        compassEnabled: false,
                        zoomControlsEnabled: false,
                        onMapCreated: (controller) {
                          if (!_mapController.isCompleted) {
                            _mapController.complete(controller);
                          }
                        },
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
                      if (tracking.trackingAvailable)
                        _DriverCard(tracking: tracking)
                      else
                        const _LocationPendingCard(),
                      if (tracking.status == 'arrived') ...[
                        const SizedBox(height: 18),
                        _DeliveryOtpCard(
                          code: _deliveryOtp,
                          isLoading: _requestingOtp,
                          onRequest: _requestOtp,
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
                    ],
                  ),
                ),
              ],
            ),
    );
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
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Updates refresh automatically.',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: AppColors.muted),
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
                color: complete ? AppColors.ink : AppColors.muted,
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
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: AppColors.white,
            child: Icon(Icons.person_outline, color: AppColors.aqua),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tracking.driver ?? 'Delivery partner',
                  style: const TextStyle(
                    color: AppColors.ink,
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
              ],
            ),
          ),
          const Icon(Icons.verified_user_outlined, color: AppColors.aqua),
        ],
      ),
    );
  }
}

class _LocationPendingCard extends StatelessWidget {
  const _LocationPendingCard();

  @override
  Widget build(BuildContext context) {
    return const ListTile(
      leading: Icon(Icons.location_searching, color: AppColors.aqua),
      title: Text('Live location will appear here'),
      subtitle: Text('The vendor has not shared a current vehicle location.'),
      tileColor: AppColors.paper,
    );
  }
}

class _DeliveryOtpCard extends StatelessWidget {
  const _DeliveryOtpCard({
    required this.code,
    required this.isLoading,
    required this.onRequest,
  });

  final String? code;
  final bool isLoading;
  final VoidCallback onRequest;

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
          const Text(
            'Delivery verification',
            style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            code == null
                ? 'Request your one-time code and share it only when the delivery is complete.'
                : 'Share this one-time code with your delivery partner after checking the delivery.',
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (code == null)
            OutlinedButton(
              onPressed: isLoading ? null : onRequest,
              child: Text(isLoading ? 'Requesting…' : 'Get delivery OTP'),
            )
          else
            SelectableText(
              code!,
              style: const TextStyle(
                color: AppColors.ink,
                fontFamily: 'IBMPlexMono',
                fontSize: 24,
                fontWeight: FontWeight.w600,
                letterSpacing: 4,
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
            'Map is unavailable. Configure your Google Maps key to view the route.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      ),
    );
  }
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
