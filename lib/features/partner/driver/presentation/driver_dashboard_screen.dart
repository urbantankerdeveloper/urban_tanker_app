import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import '../../../../core/theme/partner_theme_tokens.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/storage/session_token_store.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../data/driver_location_tracker.dart';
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
  static const _tokens = PartnerThemeTokens.light;
  String? _error;
  String? _locationError;
  bool _saving = false;
  DriverLocationTracker? _locationTracker;
  io.Socket? _socket;

  @override
  void initState() {
    super.initState();
    unawaited(_connectDriverEvents());
  }

  @override
  void dispose() {
    _locationTracker?.removeSource(this);
    _socket?.disconnect();
    _socket?.dispose();
    super.dispose();
  }

  Future<void> _connectDriverEvents() async {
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
      ..onConnect((_) => ref.invalidate(driverDashboardProvider))
      ..on('driver.order.new', (_) => ref.invalidate(driverDashboardProvider))
      ..on('driver.order.taken', (_) => ref.invalidate(driverDashboardProvider))
      ..on(
        'driver.order.assigned',
        (_) => ref.invalidate(driverDashboardProvider),
      )
      ..onConnectError((_) {
        debugPrint('Driver realtime connection failed.');
      })
      ..connect();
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

  Future<void> _openLocationSettings() async {
    try {
      final opened = await Geolocator.openAppSettings();
      if (!opened && mounted) {
        _message('Location settings could not be opened.');
      }
    } on PlatformException {
      if (mounted) _message('Location settings could not be opened.');
    }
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
    final profile = ref.watch(authControllerProvider).asData?.value;
    return Theme(
      data: PartnerTheme.apply(Theme.of(context)),
      child: Scaffold(
        body: dashboard.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _DashboardError(
            message: error is DriverRequestException
                ? error.message
                : 'Your delivery dashboard could not be loaded.',
            onRetry: () => ref.invalidate(driverDashboardProvider),
          ),
          data: (dashboard) =>
              _buildDashboard(dashboard, profile?.name, profile?.avatarUrl),
        ),
        bottomNavigationBar: _bottomNavigation(context),
      ),
    );
  }

  Widget _bottomNavigation(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: _tokens.darkerSurface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            _navItem(Icons.home_rounded, 'Home', selected: true),
            _navItem(
              Icons.assignment_outlined,
              'Orders',
              onTap: () => context.push<void>('/placeholder/driver-orders'),
            ),
            _navItem(
              Icons.currency_rupee_rounded,
              'Earnings',
              onTap: () => context.push<void>('/placeholder/driver-earnings'),
            ),
            _navItem(
              Icons.person_outline_rounded,
              'Profile',
              onTap: () => context.push<void>('/profile'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    String label, {
    bool selected = false,
    VoidCallback? onTap,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? _tokens.white.withValues(alpha: 0.1) : null,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: selected ? _tokens.white : _tokens.hint,
                size: 21,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: selected ? _tokens.white : _tokens.hint,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboard(
    DriverDashboard dashboard,
    String? profileName,
    String? profileAvatarUrl,
  ) {
    final tracker = ref.read(driverLocationTrackerProvider);
    _locationTracker = tracker;
    tracker.updateBookings(
      this,
      dashboard.orders
          .where(
            (order) => order.status == 'en_route' || order.status == 'arrived',
          )
          .map((order) => order.id),
      onError: (message) {
        if (mounted) setState(() => _locationError = message);
      },
    );
    final offers = dashboard.orders
        .where((order) => order.isAvailable)
        .toList(growable: false);
    final tripsToday = dashboard.orders
        .where((order) {
          final date = order.scheduledFor;
          final now = DateTime.now();
          return date != null &&
              date.year == now.year &&
              date.month == now.month &&
              date.day == now.day &&
              order.status == 'delivered';
        })
        .toList(growable: false);
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(driverDashboardProvider),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          if (_error != null) ...[
            _InlineError(message: _error!),
            const SizedBox(height: 12),
          ],
          if (_locationError != null) ...[
            _InlineError(message: _locationError!),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _openLocationSettings,
                  child: const Text('Location settings'),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _locationError = null);
                    ref.read(driverLocationTrackerProvider).retry();
                  },
                  child: const Text('Retry updates'),
                ),
              ],
            ),
          ],
          if (_saving) const LinearProgressIndicator(),
          _HomeHeader(
            name: profileName ?? dashboard.driver.name,
            avatarUrl: profileAvatarUrl,
            isOnline: dashboard.driver.isOnline,
            isBusy: _saving,
            onAvailabilityChanged: _setAvailability,
            onNotifications: () =>
                context.push<void>('/placeholder/notifications'),
            onProfileTap: () => context.push<void>('/profile'),
            onSignOut: _signOut,
          ),
          const SizedBox(height: 16),
          _EarningsSummaryCard(),
          const SizedBox(height: 18),
          if (dashboard.driver.isOnline && offers.isNotEmpty)
            ...offers.map(_orderCard)
          else if (!dashboard.driver.isOnline)
            const _InfoMessage(
              message: 'Go online to receive nearby delivery requests.',
            )
          else
            const _InfoMessage(
              message: 'No requests are available right now. Stay online for new requests.',
            ),
          const SizedBox(height: 16),
          _ShortcutGrid(onTap: (route) => context.push<void>(route)),
          const SizedBox(height: 16),
          const SizedBox(height: 24),
          _Heading(title: "Today's trips"),
          if (!dashboard.driver.isOnline)
            const SizedBox.shrink()
          else if (tripsToday.isEmpty)
            const _InfoMessage(message: 'No completed trips today.')
          else
            ...tripsToday.map(_tripSummary),
          ...dashboard.orders
              .where(
                (order) => !order.isAvailable && order.status != 'delivered',
              )
              .map(_tripSummary),
        ],
      ),
    );
  }

  Widget _tripSummary(DriverOrder order) {
    return InkWell(
      onTap: () => context.push<void>(
        order.status == 'en_route' || order.status == 'arrived'
            ? '/driver/trip/${order.id}'
            : '/driver/assigned/${order.id}',
      ),
      borderRadius: BorderRadius.circular(16),
      child: _TodayTripRow(order: order),
    );
  }

  Widget _orderCard(DriverOrder order) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _tokens.darkSurface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: _tokens.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  'NEW REQUEST',
                  style: TextStyle(
                    color: _tokens.darkerSurface,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Icon(Icons.circle, size: 11, color: _tokens.warningBright),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.service.replaceAll('_', ' '),
                      style: TextStyle(
                        color: _tokens.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (order.scheduledFor != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        DateFormat('d MMM · h:mm a')
                            .format(order.scheduledFor!),
                        style: TextStyle(
                          color: _tokens.white.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Trip fare',
                    style: TextStyle(
                      color: _tokens.white.withValues(alpha: 0.8),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    _money(order.amountPaise),
                    style: TextStyle(
                      color: _tokens.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_on_outlined, color: _tokens.white, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  order.location,
                  style: TextStyle(color: _tokens.white, height: 1.4),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () =>
                  context.push<void>('/driver/request/${order.id}'),
              style: FilledButton.styleFrom(
                backgroundColor: _tokens.white,
                foregroundColor: _tokens.darkerSurface,
                minimumSize: const Size(150, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
              label: const Text('View request'),
            ),
          ),
        ],
      ),
    );
  }

  String _money(int paise) => NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  ).format(paise / 100);
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.name,
    this.avatarUrl,
    required this.isOnline,
    required this.isBusy,
    required this.onAvailabilityChanged,
    required this.onNotifications,
    required this.onProfileTap,
    required this.onSignOut,
  });

  final String name;
  final String? avatarUrl;
  final bool isOnline;
  final bool isBusy;
  final ValueChanged<bool> onAvailabilityChanged;
  final VoidCallback onNotifications;
  final VoidCallback onProfileTap;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    final displayName = name.trim();
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        MediaQuery.paddingOf(context).top + 16,
        24,
        56,
      ),
      decoration: BoxDecoration(
        color: PartnerThemeTokens.light.darkerSurface,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              InkWell(
                onTap: onProfileTap,
                customBorder: const CircleBorder(),
                child: ProfileAvatar(
                  name: name,
                  imageUrl: avatarUrl,
                  radius: 26,
                  backgroundColor: tokens.borderStrong,
                  foregroundColor: tokens.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(),
                      style: TextStyle(
                        color: tokens.white.withValues(alpha: .8),
                      ),
                    ),
                    Text(
                      displayName,
                      style: TextStyle(
                        color: tokens.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Notifications',
                onPressed: onNotifications,
                style: IconButton.styleFrom(
                  backgroundColor: tokens.white.withValues(alpha: .1),
                  foregroundColor: tokens.white,
                  side: BorderSide(color: tokens.white.withValues(alpha: .18)),
                ),
                icon: const Icon(Icons.notifications_none_rounded),
              ),
              PopupMenuButton<String>(
                tooltip: 'Account menu',
                onSelected: (_) => onSignOut(),
                icon: Icon(Icons.more_vert, color: tokens.white),
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'signout', child: Text('Sign out')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 24),
          _OnlineStatusCard(
            isOnline: isOnline,
            isBusy: isBusy,
            onChanged: onAvailabilityChanged,
            compact: true,
          ),
        ],
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }
}

class _OnlineStatusCard extends StatelessWidget {
  const _OnlineStatusCard({
    required this.isOnline,
    required this.isBusy,
    required this.onChanged,
    this.compact = false,
  });

  final bool isOnline;
  final bool isBusy;
  final ValueChanged<bool> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 16 : 18,
        vertical: compact ? 14 : 18,
      ),
      decoration: BoxDecoration(
        color: compact ? tokens.white.withValues(alpha: .1) : tokens.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: compact
              ? tokens.white.withValues(alpha: .2)
              : tokens.borderStrong,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: isOnline ? tokens.successBright : tokens.hint,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isOnline ? "You're online" : "You're offline",
                  style: TextStyle(
                    color: compact ? tokens.white : tokens.darkerSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  isOnline
                      ? 'Receiving orders near your location'
                      : 'Go online to receive nearby orders',
                  style: TextStyle(
                    color: compact
                        ? tokens.white.withValues(alpha: .8)
                        : tokens.muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: isOnline,
            onChanged: isBusy ? null : onChanged,
            activeTrackColor: tokens.successBright,
          ),
        ],
      ),
    );
  }
}

class _EarningsSummaryCard extends StatelessWidget {
  const _EarningsSummaryCard();

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: tokens.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: tokens.darkerSurface.withValues(alpha: .09),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "TODAY'S EARNINGS",
                      style: TextStyle(
                        color: tokens.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '—',
                      style: TextStyle(
                        color: tokens.darkerSurface,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'Earnings summary unavailable',
                      style: TextStyle(color: tokens.muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () =>
                    context.push<void>('/placeholder/driver-payouts'),
                icon: const Icon(Icons.chevron_right_rounded, size: 18),
                label: const Text('Payouts'),
                style: TextButton.styleFrom(
                  foregroundColor: tokens.primary,
                  backgroundColor: tokens.pageBackground,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: const [
              Expanded(child: _MetricPlaceholder(label: 'Rating')),
              Expanded(child: _MetricPlaceholder(label: 'Acceptance')),
              Expanded(child: _MetricPlaceholder(label: 'Trips')),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricPlaceholder extends StatelessWidget {
  const _MetricPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Column(
      children: [
        Text(label, style: TextStyle(color: tokens.muted, fontSize: 12)),
        const SizedBox(height: 4),
        Text(
          '—',
          style: TextStyle(
            color: tokens.darkerSurface,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _ShortcutGrid extends StatelessWidget {
  const _ShortcutGrid({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    const shortcuts = [
      (Icons.assignment_outlined, 'Orders', '/placeholder/driver-orders'),
      (
        Icons.account_balance_wallet_outlined,
        'Payouts',
        '/placeholder/driver-payouts',
      ),
      (
        Icons.folder_open_outlined,
        'Documents',
        '/placeholder/driver-documents',
      ),
      (Icons.headset_mic_outlined, 'Support', '/placeholder/support'),
    ];
    const tokens = PartnerThemeTokens.light;
    return Row(
      children: [
        for (final item in shortcuts)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () => onTap(item.$3),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: tokens.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: tokens.borderStrong),
                  ),
                  child: Column(
                    children: [
                      Icon(item.$1, color: tokens.primary),
                      const SizedBox(height: 6),
                      Text(
                        item.$2,
                        style: TextStyle(
                          color: tokens.darkerSurface,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _TodayTripRow extends StatelessWidget {
  const _TodayTripRow({required this.order});

  final DriverOrder order;

  @override
  Widget build(BuildContext context) {
    const tokens = PartnerThemeTokens.light;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.borderStrong),
      ),
      child: Row(
        children: [
          Icon(
            order.status == 'delivered'
                ? Icons.check_circle
                : Icons.local_shipping_outlined,
            color: order.status == 'delivered'
                ? tokens.successBright
                : tokens.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.service.replaceAll('_', ' '),
                  style: TextStyle(
                    color: tokens.darkerSurface,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  order.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: tokens.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                NumberFormat.currency(
                  locale: 'en_IN',
                  symbol: '₹',
                  decimalDigits: 0,
                ).format(order.amountPaise / 100),
                style: TextStyle(
                  color: tokens.darkerSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                _statusLabel(order.status),
                style: TextStyle(
                  color: order.status == 'delivered'
                      ? tokens.success
                      : tokens.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _statusLabel(String status) {
    return switch (status) {
      'delivered' => 'Delivered',
      'accepted' => 'Accepted',
      'en_route' => 'On the way',
      'arrived' => 'Arrived',
      _ => status.replaceAll('_', ' '),
    };
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: PartnerThemeTokens.light.darkerSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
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
        color: PartnerThemeTokens.light.white,
        border: Border.all(color: PartnerThemeTokens.light.borderStrong),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(color: PartnerThemeTokens.light.muted),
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
      decoration: BoxDecoration(
        color: PartnerThemeTokens.light.warningTint,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: TextStyle(color: PartnerThemeTokens.light.danger),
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
              style: TextStyle(color: PartnerThemeTokens.light.danger),
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
