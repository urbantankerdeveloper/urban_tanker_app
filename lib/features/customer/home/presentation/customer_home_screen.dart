import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/maps/app_map.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../booking/domain/customer_order.dart';
import '../../booking/domain/customer_service.dart';
import '../../booking/presentation/customer_repository_provider.dart';

class CustomerHomeScreen extends ConsumerStatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  ConsumerState<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends ConsumerState<CustomerHomeScreen> {
  static const _defaultCamera = AppMapCamera(
    center: AppMapPoint(20.5937, 78.9629),
    zoom: 5.2,
  );

  final _mapController = AppMapController();
  bool _isLocating = false;
  bool _hasLocationPermission = false;
  String _locationLabel = 'Current location';
  AppMapMarker? _searchMarker;

  @override
  void initState() {
    super.initState();
  }

  Future<void> _showCurrentLocation() async {
    if (_isLocating) return;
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
      await _mapController.moveTo(
        AppMapPoint(position.latitude, position.longitude),
        zoom: 15,
      );
      String label = _locationLabel;
      try {
        final placemark = await Geocoding().placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemark.isNotEmpty) {
          final place = placemark.first;
          label = [
            place.locality,
            place.administrativeArea,
          ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
        }
      } catch (_) {
        label = 'Current location';
      }
      if (mounted) {
        setState(() {
          _hasLocationPermission = true;
          _locationLabel = label;
          _searchMarker = null;
        });
      }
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

  Future<void> _searchLocation() async {
    final result = await showModalBottomSheet<_LocationSearchResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _LocationSearchSheet(),
    );
    if (result == null || !mounted) return;
    setState(() {
      _locationLabel = result.label;
      _hasLocationPermission = false;
      _searchMarker = AppMapMarker(
        id: 'selected-location',
        point: result.point,
        title: result.label,
      );
    });
    await _mapController.moveTo(result.point, zoom: 15);
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).asData?.value;
    final services = ref.watch(customerServicesProvider);
    final orders = ref.watch(customerOrdersProvider);
    final mapHeight = MediaQuery.sizeOf(context).height * 0.57;

    return Scaffold(
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: mapHeight,
            child: AppMap(
              initialCamera: _defaultCamera,
              controller: _mapController,
              markers: [?_searchMarker],
              myLocationEnabled: _hasLocationPermission,
              centerOnCurrentPosition: true,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _profileButton(
                    context,
                    name: session?.name ?? '',
                    imageUrl: session?.avatarUrl,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _searchLocation,
                          borderRadius: BorderRadius.circular(24),
                          child: Container(
                            height: 48,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x18000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            alignment: Alignment.center,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on,
                                  size: 16,
                                  color: AppColors.aqua,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _locationLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: AppColors.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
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
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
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
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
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
                              hintText: 'Where do you need service?',
                              suffixIcon: _NowBadge(),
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
                          orders.when(
                            loading: () => const SizedBox.shrink(),
                            error: (_, _) => const SizedBox.shrink(),
                            data: (items) {
                              final active = items.where(
                                (order) =>
                                    order.status != 'delivered' &&
                                    order.status != 'cancelled',
                              );
                              if (active.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final order = active.first;
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: _ActiveBookingCard(order: order),
                              );
                            },
                          ),
                          _YearlyPlanBanner(
                            onTap: () => context.push<void>('/customer/plans'),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'How it works',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 12),
                          const _HowItWorksRow(
                            number: '1',
                            text: 'Choose a service',
                            boldText: ' and share your site',
                          ),
                          const Divider(height: 24),
                          const _HowItWorksRow(
                            number: '2',
                            text: 'Get a verified partner',
                            boldText: ' assigned',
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
      color: Theme.of(context).colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        tooltip: label,
        onPressed: onPressed,
        icon: Icon(icon, color: Theme.of(context).colorScheme.onSurface),
      ),
    );
  }

  Widget _profileButton(
    BuildContext context, {
    required String name,
    String? imageUrl,
  }) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        tooltip: 'Account',
        onPressed: () => context.push<void>('/customer/account'),
        icon: ProfileAvatar(name: name, imageUrl: imageUrl, radius: 16),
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

class _LocationSearchResult {
  const _LocationSearchResult({required this.label, required this.point});

  final String label;
  final AppMapPoint point;
}

class _LocationSearchSheet extends StatefulWidget {
  const _LocationSearchSheet();

  @override
  State<_LocationSearchSheet> createState() => _LocationSearchSheetState();
}

class _LocationSearchSheetState extends State<_LocationSearchSheet> {
  final _queryController = TextEditingController();
  List<_LocationSearchResult> _results = const [];
  String? _error;
  bool _searching = false;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final query = _queryController.text.trim();
    if (query.isEmpty || _searching) return;
    setState(() {
      _searching = true;
      _error = null;
      _results = const [];
    });
    try {
      final matches = await Geocoding().locationFromAddress(query);
      final seen = <String>{};
      final results = matches
          .where(
            (match) =>
                match.latitude.isFinite &&
                match.longitude.isFinite &&
                match.latitude >= -90 &&
                match.latitude <= 90 &&
                match.longitude >= -180 &&
                match.longitude <= 180,
          )
          .where(
            (match) => seen.add(
              '${match.latitude.toStringAsFixed(5)},${match.longitude.toStringAsFixed(5)}',
            ),
          )
          .take(5)
          .map(
            (match) => _LocationSearchResult(
              label: query,
              point: AppMapPoint(match.latitude, match.longitude),
            ),
          )
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _results = results;
        if (results.isEmpty) {
          _error = 'No matching location found. Try adding the city or region.';
        }
      });
    } on PlatformException {
      if (mounted) {
        setState(
          () => _error =
              'Location search is unavailable right now. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Search location',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Enter an address, area, or city to move the map.',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _queryController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'e.g. Adyar, Chennai',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Search',
                  onPressed: _searching ? null : _search,
                  icon: _searching
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.arrow_forward_rounded),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.coralStrong),
              ),
            ],
            if (_results.isNotEmpty) ...[
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final result = _results[index];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.aqua,
                      ),
                      title: Text(
                        result.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${result.point.latitude.toStringAsFixed(4)}, '
                        '${result.point.longitude.toStringAsFixed(4)}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).pop(result),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NowBadge extends StatelessWidget {
  const _NowBadge();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.line),
        ),
        alignment: Alignment.center,
        child: Text(
          'Now',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}

class _ActiveBookingCard extends StatelessWidget {
  const _ActiveBookingCard({required this.order});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.lineStrong),
      ),
      child: Row(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: AppColors.teal50,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.local_shipping_rounded,
              color: AppColors.aqua,
              size: 34,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.service,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _activeStatusLabel(order.status),
                  style: const TextStyle(color: AppColors.muted),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () => contextPushTracking(context, order),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              minimumSize: const Size(96, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
            child: const Text('Track Booking'),
          ),
        ],
      ),
    );
  }
}

void contextPushTracking(BuildContext context, CustomerOrder order) {
  context.push<void>(
    '/customer/tracking?id=${Uri.encodeComponent(order.id)}&reference=${Uri.encodeComponent(order.reference)}',
  );
}

String _activeStatusLabel(String status) {
  return switch (status) {
    'pending_vendor' => 'Finding a vendor',
    'vendor_assigned' => 'Vendor assigned',
    'accepted' => 'Order accepted',
    'en_route' => 'On the way',
    'arrived' => 'Tanker has arrived',
    _ => 'In progress',
  };
}

class _YearlyPlanBanner extends StatelessWidget {
  const _YearlyPlanBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Yearly plans',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'One plan. A whole year covered.',
                    style: TextStyle(color: AppColors.white),
                  ),
                ],
              ),
            ),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.arrow_forward_rounded,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HowItWorksRow extends StatelessWidget {
  const _HowItWorksRow({
    required this.number,
    required this.text,
    required this.boldText,
  });

  final String number;
  final String text;
  final String boldText;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.secondaryContainer,
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSecondaryContainer,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodyLarge
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
              children: [
                TextSpan(
                  text: text,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: boldText),
              ],
            ),
          ),
        ),
      ],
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
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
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
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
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
