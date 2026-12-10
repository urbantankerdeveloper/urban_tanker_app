import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../domain/driver_dashboard.dart';
import '../domain/driver_repository.dart';
import 'driver_repository_provider.dart';

class DriverDashboardScreen extends ConsumerStatefulWidget {
  const DriverDashboardScreen({super.key});

  @override
  ConsumerState<DriverDashboardScreen> createState() =>
      _DriverDashboardScreenState();
}

class _DriverDashboardScreenState extends ConsumerState<DriverDashboardScreen> {
  String? _error;
  bool _saving = false;
  Timer? _locationTimer;
  late final Future<String> _mapStyle;

  @override
  void initState() {
    super.initState();
    _mapStyle = rootBundle.loadString('assets/map_style.json');
    _locationTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _sendLocationIfOnTrip(),
    );
  }

  @override
  void dispose() {
    _locationTimer?.cancel();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<Position?> _currentPosition({bool showMessage = true}) async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (showMessage) _message('Turn on location services to go online.');
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (showMessage) {
        _message('Allow location access to go online and share trip updates.');
      }
      return null;
    }
    return Geolocator.getCurrentPosition();
  }

  Future<void> _setAvailability(bool isOnline) async {
    Position? position;
    if (isOnline) {
      try {
        position = await _currentPosition();
      } on PlatformException {
        _message('Your current location could not be loaded.');
        return;
      }
      if (position == null) return;
    }

    await _runAction(() async {
      final repository = ref.read(driverRepositoryProvider);
      await repository.setAvailability(isOnline);
      if (position != null) {
        await repository.updateLocation(
          latitude: position.latitude,
          longitude: position.longitude,
          accuracy: position.accuracy,
        );
      }
    });
  }

  Future<void> _sendLocationIfOnTrip() async {
    final dashboard = ref.read(driverDashboardProvider).asData?.value;
    if (dashboard == null ||
        !dashboard.driver.isOnline ||
        !dashboard.orders.any(
          (order) => order.status == 'en_route' || order.status == 'arrived',
        )) {
      return;
    }
    try {
      final position = await _currentPosition(showMessage: false);
      if (position == null || !mounted) {
        if (mounted) {
          setState(
            () =>
                _error = 'Allow location access to keep trip location updated.',
          );
        }
        return;
      }
      await ref
          .read(driverRepositoryProvider)
          .updateLocation(
            latitude: position.latitude,
            longitude: position.longitude,
            accuracy: position.accuracy,
          );
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Trip location could not be updated.');
      }
    } on LocationServiceDisabledException {
      if (mounted) {
        setState(
          () => _error = 'Turn on location services to update trip location.',
        );
      }
    } on PermissionDeniedException {
      if (mounted) {
        setState(
          () => _error = 'Allow location access to update trip location.',
        );
      }
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<bool> _runAction(Future<void> Function() action) async {
    var succeeded = false;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await action();
      succeeded = true;
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) {
        ref.invalidate(driverDashboardProvider);
        setState(() => _saving = false);
      }
    }
    return succeeded;
  }

  Future<void> _advanceOrder(DriverOrder order) async {
    if (order.isAvailable) {
      await _runAction(
        () => ref.read(driverRepositoryProvider).acceptOrder(order.id),
      );
      return;
    }
    if (order.status == 'accepted') {
      final started = await _runAction(
        () => ref
            .read(driverRepositoryProvider)
            .updateOrderStatus(orderId: order.id, status: 'en_route'),
      );
      if (started) await _pushCurrentLocation();
      return;
    }
    if (order.status == 'en_route') {
      await _runAction(
        () => ref
            .read(driverRepositoryProvider)
            .updateOrderStatus(orderId: order.id, status: 'arrived'),
      );
      return;
    }
    if (order.status == 'arrived') {
      final otp = await showDialog<String>(
        context: context,
        builder: (context) => const _DeliveryOtpDialog(),
      );
      if (otp == null) return;
      await _runAction(
        () => ref
            .read(driverRepositoryProvider)
            .verifyDelivery(orderId: order.id, otp: otp),
      );
    }
  }

  Future<void> _pushCurrentLocation() async {
    try {
      final position = await _currentPosition(showMessage: false);
      if (position == null) {
        if (mounted) {
          setState(
            () => _error = 'Allow location access to update trip location.',
          );
        }
        return;
      }
      await ref
          .read(driverRepositoryProvider)
          .updateLocation(
            latitude: position.latitude,
            longitude: position.longitude,
            accuracy: position.accuracy,
          );
    } on LocationServiceDisabledException {
      if (mounted) {
        setState(
          () => _error = 'Turn on location services to update trip location.',
        );
      }
    } on PermissionDeniedException {
      if (mounted) {
        setState(
          () => _error = 'Allow location access to update trip location.',
        );
      }
    } on DriverRequestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _signOut() async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) context.go('/auth/partner');
    } on PlatformException {
      _message('Unable to clear saved credentials.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(driverDashboardProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Delivery partner'),
        actions: [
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
          message: error is DriverRequestException
              ? error.message
              : 'Your delivery dashboard could not be loaded.',
          onRetry: () => ref.invalidate(driverDashboardProvider),
        ),
        data: _buildDashboard,
      ),
    );
  }

  Widget _buildDashboard(DriverDashboard dashboard) {
    final activeOrders = dashboard.orders
        .where((order) => !order.isAvailable)
        .toList(growable: false);
    final offers = dashboard.orders
        .where((order) => order.isAvailable)
        .toList(growable: false);
    final activeOrder = activeOrders.isEmpty ? null : activeOrders.first;
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(driverDashboardProvider),
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (_error != null) ...[
            _InlineError(message: _error!),
            const SizedBox(height: 12),
          ],
          if (_saving) const LinearProgressIndicator(),
          _AvailabilityCard(
            name: dashboard.driver.name,
            isOnline: dashboard.driver.isOnline,
            isBusy: _saving,
            onChanged: _setAvailability,
          ),
          if (activeOrder != null && activeOrder.latitude != null) ...[
            const SizedBox(height: 14),
            _ActiveTripMap(
              order: activeOrder,
              style: _mapStyle,
              apiKeyConfigured: ref
                  .watch(appConfigProvider)
                  .googleMapsApiKey
                  .isNotEmpty,
            ),
          ],
          if (activeOrders.isNotEmpty) ...[
            const SizedBox(height: 22),
            _Heading(title: 'Current delivery'),
            ...activeOrders.map(_orderCard),
          ],
          const SizedBox(height: 22),
          _Heading(title: 'New delivery requests', count: offers.length),
          if (!dashboard.driver.isOnline)
            const _InfoMessage(
              message: 'Go online to receive nearby delivery requests.',
            )
          else if (offers.isEmpty)
            const _InfoMessage(
              message: 'No requests are available right now. Stay online for new requests.',
            )
          else
            ...offers.map(_orderCard),
        ],
      ),
    );
  }

  Widget _orderCard(DriverOrder order) {
    final action = order.isAvailable
        ? 'Accept request'
        : switch (order.status) {
            'accepted' => 'Start trip',
            'en_route' => 'Mark arrived',
            'arrived' => 'Verify delivery OTP',
            _ => null,
          };
    return Card(
      margin: const EdgeInsets.only(top: 10),
      color: AppColors.white,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    order.service.replaceAll('_', ' '),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                _OrderStatus(
                  status: order.status,
                  isAvailable: order.isAvailable,
                ),
              ],
            ),
            const SizedBox(height: 4),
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
                  color: AppColors.aqua,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(order.location)),
              ],
            ),
            if (order.scheduledFor != null) ...[
              const SizedBox(height: 7),
              Text(
                DateFormat('EEE, d MMM · h:mm a').format(order.scheduledFor!),
                style: const TextStyle(color: AppColors.muted),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    NumberFormat.currency(
                      locale: 'en_IN',
                      symbol: '₹',
                      decimalDigits: 0,
                    ).format(order.amountPaise / 100),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (action != null)
                  FilledButton(
                    onPressed: _saving ? null : () => _advanceOrder(order),
                    child: Text(action),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AvailabilityCard extends StatelessWidget {
  const _AvailabilityCard({
    required this.name,
    required this.isOnline,
    required this.isBusy,
    required this.onChanged,
  });

  final String name;
  final bool isOnline;
  final bool isBusy;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: isOnline ? AppColors.teal50 : AppColors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.white,
              child: Icon(
                isOnline ? Icons.directions_car : Icons.person_outline,
                color: AppColors.aqua,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hello, $name',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    isOnline ? 'You are online' : 'You are offline',
                    style: const TextStyle(color: AppColors.muted),
                  ),
                ],
              ),
            ),
            Switch(value: isOnline, onChanged: isBusy ? null : onChanged),
          ],
        ),
      ),
    );
  }
}

class _ActiveTripMap extends StatelessWidget {
  const _ActiveTripMap({
    required this.order,
    required this.style,
    required this.apiKeyConfigured,
  });

  final DriverOrder order;
  final Future<String> style;
  final bool apiKeyConfigured;

  @override
  Widget build(BuildContext context) {
    if (!apiKeyConfigured) {
      return const _InfoMessage(
        message: 'Add a Google Maps API key to show the delivery location.',
      );
    }
    return FutureBuilder<String>(
      future: style,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox(
            height: 190,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final destination = LatLng(order.latitude!, order.longitude!);
        return SizedBox(
          height: 190,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: destination,
                zoom: 14,
              ),
              style: snapshot.data,
              markers: {
                Marker(
                  markerId: const MarkerId('delivery-site'),
                  position: destination,
                  infoWindow: const InfoWindow(title: 'Delivery site'),
                ),
              },
              compassEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              myLocationButtonEnabled: false,
            ),
          ),
        );
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, this.count});

  final String title;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w700),
          ),
        ),
        if (count != null)
          Text('$count', style: const TextStyle(color: AppColors.muted)),
      ],
    );
  }
}

class _OrderStatus extends StatelessWidget {
  const _OrderStatus({required this.status, required this.isAvailable});

  final String status;
  final bool isAvailable;

  @override
  Widget build(BuildContext context) {
    final label = isAvailable
        ? 'New'
        : switch (status) {
            'accepted' => 'Accepted',
            'en_route' => 'On the way',
            'arrived' => 'Arrived',
            _ => status,
          };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.teal700,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _InfoMessage extends StatelessWidget {
  const _InfoMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.muted)),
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
      decoration: BoxDecoration(
        color: AppColors.teal50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: const TextStyle(color: AppColors.coralStrong),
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
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
