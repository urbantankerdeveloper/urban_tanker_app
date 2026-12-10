import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/urban_tanker_wordmark.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../booking/domain/customer_service.dart';
import '../../booking/presentation/customer_repository_provider.dart';

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  static const _defaultCamera = CameraPosition(
    target: LatLng(20.5937, 78.9629),
    zoom: 5.2,
  );

  final _mapController = Completer<GoogleMapController>();
  late final Future<String> _mapStyle;
  bool _isLocating = false;
  bool _hasLocationPermission = false;

  @override
  void initState() {
    super.initState();
    _mapStyle = rootBundle.loadString('assets/map_style.json');
  }

  Future<void> _showCurrentLocation() async {
    if (_isLocating) return;
    if (ref.read(appConfigProvider).googleMapsApiKey.isEmpty) {
      _showMessage('Add a Google Maps API key to use map location.');
      return;
    }
    setState(() => _isLocating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _showMessage('Turn on location services to center the map.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showMessage('Allow location access to center the map.');
        return;
      }

      final position = await Geolocator.getCurrentPosition();
      final controller = await _mapController.future;
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(
          LatLng(position.latitude, position.longitude),
          15,
        ),
      );
      if (mounted) setState(() => _hasLocationPermission = true);
    } on PlatformException {
      _showMessage('Your current location could not be loaded.');
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(appConfigProvider);
    final session = ref.watch(authControllerProvider).asData?.value;
    final services = ref.watch(customerServicesProvider);
    final mapHeight = MediaQuery.sizeOf(context).height * 0.57;

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: mapHeight,
            child: FutureBuilder<String>(
              future: _mapStyle,
              builder: (context, snapshot) {
                if (!snapshot.hasData || config.googleMapsApiKey.isEmpty) {
                  return const _MapConfigurationMessage();
                }
                return GoogleMap(
                  initialCameraPosition: _defaultCamera,
                  style: snapshot.data,
                  myLocationEnabled: _hasLocationPermission,
                  myLocationButtonEnabled: false,
                  compassEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  onMapCreated: (controller) {
                    if (!_mapController.isCompleted) {
                      _mapController.complete(controller);
                    }
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const UrbanTankerWordmark(height: 27),
                  _roundButton(
                    icon: Icons.notifications_none_rounded,
                    label: 'Notifications',
                    onPressed: () =>
                        context.push<void>('/placeholder/notifications'),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: MediaQuery.paddingOf(context).top + 64,
            right: 16,
            child: _roundButton(
              icon: _isLocating
                  ? Icons.hourglass_top_rounded
                  : Icons.my_location_rounded,
              label: 'Use my location',
              onPressed: _showCurrentLocation,
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.51,
            minChildSize: 0.42,
            maxChildSize: 0.88,
            builder: (context, scrollController) => Container(
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x22000000),
                    blurRadius: 18,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: CustomScrollView(
                controller: scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: Container(
                              width: 38,
                              height: 4,
                              decoration: BoxDecoration(
                                color: AppColors.line,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Good ${_greeting()}, ${session?.name?.split(' ').first ?? 'there'}',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'What service do you need today?',
                            style: TextStyle(color: AppColors.muted),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            readOnly: true,
                            onTap: () =>
                                context.push<void>('/customer/booking'),
                            decoration: const InputDecoration(
                              prefixIcon: Icon(Icons.search_rounded),
                              hintText: 'Where should we deliver?',
                              suffixIcon: Icon(Icons.my_location_outlined),
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Services',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              TextButton(
                                onPressed: () =>
                                    context.push<void>('/customer/booking'),
                                child: const Text('See all'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  services.when(
                    loading: () => const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    ),
                    error: (error, stackTrace) => SliverToBoxAdapter(
                      child: _ServiceLoadError(
                        onRetry: () => ref.invalidate(customerServicesProvider),
                      ),
                    ),
                    data: (items) => SliverToBoxAdapter(
                      child: SizedBox(
                        height: 110,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(width: 10),
                          itemBuilder: (context, index) => _ServiceCard(
                            service: items[index],
                            onTap: () => context.push<void>(
                              '/customer/booking?service=${Uri.encodeComponent(items[index].code)}',
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Plan your next delivery',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 10),
                          _QuickAction(
                            icon: Icons.local_shipping_outlined,
                            title: 'Book a tanker',
                            subtitle: 'Choose a service and delivery time',
                            onTap: () =>
                                context.push<void>('/customer/booking'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Bookings',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            label: 'Plans',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            label: 'Account',
          ),
        ],
        onDestinationSelected: (index) {
          if (index == 0) return;
          final route = switch (index) {
            1 => '/customer/bookings',
            2 => '/customer/plans',
            _ => '/customer/account',
          };
          context.push<void>(route);
        },
      ),
    );
  }

  Widget _roundButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: AppColors.white,
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, color: AppColors.ink),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'morning';
    if (hour < 17) return 'afternoon';
    return 'evening';
  }
}

class _MapConfigurationMessage extends StatelessWidget {
  const _MapConfigurationMessage();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.teal50,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Add a Google Maps API key to show the map.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ),
      ),
    );
  }
}

class _ServiceLoadError extends StatelessWidget {
  const _ServiceLoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        children: [
          const Text(
            'Services could not be loaded. Check your connection and try again.',
            style: TextStyle(color: AppColors.coralStrong),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({required this.service, required this.onTap});

  final CustomerService service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (service.code) {
      'water_tanker' => Icons.water_drop_outlined,
      'sewage_tanker' => Icons.cleaning_services_outlined,
      'borewell' => Icons.water_outlined,
      'rmc' => Icons.apartment_outlined,
      _ => Icons.local_shipping_outlined,
    };
    return SizedBox(
      width: 94,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.paper,
            border: Border.all(color: AppColors.line),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: AppColors.aqua, size: 23),
                const SizedBox(height: 7),
                Text(
                  service.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.teal50,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: const CircleAvatar(
          backgroundColor: AppColors.white,
          child: Icon(Icons.water_drop_outlined, color: AppColors.aqua),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
      ),
    );
  }
}
