import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../../../core/theme/app_shad_theme.dart';
import '../../../features/auth/domain/entities/auth_session.dart';
import '../../../features/auth/presentation/auth_controller.dart';

class AdminShellScreen extends ConsumerStatefulWidget {
  const AdminShellScreen({
    required this.child,
    required this.location,
    super.key,
  });

  final Widget child;
  final String location;

  @override
  ConsumerState<AdminShellScreen> createState() => _AdminShellScreenState();
}

class _AdminShellScreenState extends ConsumerState<AdminShellScreen>
    with WidgetsBindingObserver {
  static const _idleLockDuration = Duration(minutes: 15);
  static const _secureStorage = FlutterSecureStorage();
  static const _operationsTabs = [
    _AdminTab('Home', Icons.home_outlined, '/admin/home'),
    _AdminTab('Bookings', Icons.receipt_long_outlined, '/admin/bookings'),
    _AdminTab('Partners', Icons.groups_outlined, '/admin/partners'),
    _AdminTab('Settings', Icons.settings_outlined, '/admin/settings'),
  ];
  static const _financeTabs = [
    _AdminTab('Home', Icons.home_outlined, '/admin/home'),
    _AdminTab('Payments', Icons.payments_outlined, '/admin/payments'),
    _AdminTab('Settings', Icons.settings_outlined, '/admin/settings'),
  ];

  Timer? _idleTimer;
  DateTime _lastActivity = DateTime.now();
  DateTime? _backgroundedAt;
  bool _securityReady = false;
  String? _securityError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_ensureMpin());
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _ensureMpin() async {
    try {
      final savedMpin = await _secureStorage.read(
        key: 'urban_tanker_admin_mpin',
      );
      if (!mounted) return;
      if (savedMpin == null) {
        context.go('/auth/mpin?mode=setup&role=admin');
        return;
      }
      setState(() => _securityReady = true);
      _resetIdleTimer();
    } on PlatformException {
      if (mounted) {
        setState(
          () => _securityError = 'Secure session storage is unavailable.',
        );
      }
    } on MissingPluginException {
      if (mounted) {
        setState(
          () => _securityError = 'Secure session storage is unavailable.',
        );
      }
    }
  }

  void _recordActivity() {
    if (_securityReady) _resetIdleTimer();
  }

  void _resetIdleTimer() {
    _idleTimer?.cancel();
    _lastActivity = DateTime.now();
    _idleTimer = Timer(_idleLockDuration, _lockSession);
  }

  void _lockSession() {
    if (!mounted) return;
    context.go('/auth/mpin?mode=unlock&role=admin');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (state == AppLifecycleState.resumed) {
      final inactiveAt = _backgroundedAt;
      _backgroundedAt = null;
      if (inactiveAt != null &&
          DateTime.now().difference(_lastActivity) >= _idleLockDuration) {
        _lockSession();
      } else {
        _resetIdleTimer();
      }
    }
  }

  int _selectedIndex(List<_AdminTab> tabs) {
    final index = tabs.indexWhere(
      (tab) => widget.location.startsWith(tab.location),
    );
    return index < 0 ? 0 : index;
  }

  Future<void> _signOut() async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (mounted) context.go('/auth/customer');
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to clear saved credentials.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider).asData?.value;
    if (!_securityReady) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Center(
          child: _securityError == null
              ? const CircularProgressIndicator(color: Color(0xFF0E4F58))
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_securityError!),
                    TextButton(
                      onPressed: _signOut,
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
        ),
      );
    }
    if (session == null || session.role != UserRole.admin) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Listener(
      onPointerDown: (_) => _recordActivity(),
      child: Theme(
        data: Theme.of(context).copyWith(
          scaffoldBackgroundColor: Theme.of(context).colorScheme.surface,
          textTheme: Theme.of(context).textTheme.apply(fontFamily: 'Inter'),
        ),
        child: ShadTheme(
          data: Theme.of(context).brightness == Brightness.dark
              ? AppShadTheme.adminDark
              : AppShadTheme.admin,
          child: Scaffold(
            body: SafeArea(child: widget.child),
            bottomNavigationBar: _buildNavigation(session.adminRole),
          ),
        ),
      ),
    );
  }

  Widget _buildNavigation(AdminRole? adminRole) {
    final tabs = adminRole == null
        ? const [_AdminTab('Home', Icons.home_outlined, '/admin/home')]
        : adminRole == AdminRole.finance
        ? _financeTabs
        : _operationsTabs;
    final selectedIndex = _selectedIndex(tabs);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xFF062F34),
            borderRadius: BorderRadius.circular(20),
          ),
          child: SizedBox(
            height: 68,
            child: Row(
              children: [
                for (var index = 0; index < tabs.length; index++)
                  Expanded(
                    child: _buildTab(index, selectedIndex, tabs, adminRole),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTab(
    int index,
    int selectedIndex,
    List<_AdminTab> tabs,
    AdminRole? adminRole,
  ) {
    final tab = tabs[index];
    final isSelected = selectedIndex == index;
    final isAllowed = canAccessAdminRoute(adminRole, tab.location);
    return Semantics(
      button: true,
      selected: isSelected,
      label: tab.label,
      child: InkWell(
        onTap: () {
          _recordActivity();
          context.go(isAllowed ? tab.location : '/admin/forbidden');
        },
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                tab.icon,
                size: 20,
                color: isSelected ? Colors.white : const Color(0xFF9DB5B7),
              ),
              const SizedBox(height: 4),
              Text(
                tab.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? Colors.white : const Color(0xFF9DB5B7),
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminWorkspaceScreen extends ConsumerWidget {
  const AdminWorkspaceScreen({
    required this.title,
    required this.description,
    super.key,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adminRole = ref
        .watch(authControllerProvider)
        .asData
        ?.value
        ?.adminRole;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          color: const Color(0xFF0E4F58),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (title == 'Dashboard' && adminRole != null) ...[
                const SizedBox(height: 6),
                Text(
                  adminRole.label,
                  style: const TextStyle(
                    color: Color(0xFFD8E6E8),
                    fontSize: 14,
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (title == 'Dashboard')
                _InfoCard(
                  icon: Icons.verified_user_outlined,
                  heading: 'Your admin workspace is ready',
                  detail: 'Operational data will appear here when the dashboard phase is connected.',
                )
              else
                _InfoCard(
                  icon: Icons.construction_outlined,
                  heading: title,
                  detail: description,
                ),
              if (title == 'Settings') ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () =>
                      context.go('/auth/mpin?mode=unlock&role=admin'),
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Lock workspace'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF0E4F58),
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await ref.read(authControllerProvider.notifier).signOut();
                      if (context.mounted) context.go('/auth/customer');
                    } on PlatformException {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Unable to clear saved credentials.'),
                          ),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Sign out'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFBE123C),
                    minimumSize: const Size.fromHeight(48),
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

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.heading,
    required this.detail,
  });

  final IconData icon;
  final String heading;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFDCE5E8)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF0E4F58)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heading,
                  style: const TextStyle(
                    color: Color(0xFF103A3F),
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  detail,
                  style: const TextStyle(color: Color(0xFF58677B), height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminTab {
  const _AdminTab(this.label, this.icon, this.location);

  final String label;
  final IconData icon;
  final String location;
}
