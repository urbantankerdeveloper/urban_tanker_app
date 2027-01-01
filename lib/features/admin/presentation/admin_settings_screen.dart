import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:local_auth/local_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_appearance_setting.dart';
import '../../../core/widgets/profile_avatar.dart';
import '../../auth/domain/entities/auth_session.dart';
import '../../auth/presentation/auth_controller.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminSettingsScreen extends ConsumerWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).asData?.value;
    final role = session?.adminRole;
    final notificationSettings = role == AdminRole.superAdmin
        ? ref.watch(adminNotificationSettingsProvider)
        : null;
    final coupons = role == AdminRole.superAdmin
        ? ref.watch(adminCouponsProvider(1))
        : null;

    final unassignedMinutes = _stringValue(
      notificationSettings?.asData?.value['unassignedAlertMinutes'],
    );
    final recipientCount =
        _recipientCount(notificationSettings?.asData?.value) ?? '';
    final activeCouponCount = coupons?.asData?.value.rows
        .where((coupon) => coupon['is_active'] == true)
        .length;

    return Column(
      children: [
        _SettingsHeader(session: session),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              if (role == AdminRole.superAdmin) ...[
                const _SettingsGroupTitle('PRICING AND OFFERS'),
                const SizedBox(height: 10),
                _SettingsCard(
                  children: [
                    _SettingsRow(
                      title: 'Tanker pricing',
                      onTap: () => context.go('/admin/pricing'),
                    ),
                    _SettingsRow(
                      title: 'Fees, tax and surcharge',
                      value: null,
                      onTap: () => context.go(
                        '/placeholder/settings-fees-tax-surcharge',
                      ),
                    ),
                    _SettingsRow(
                      title: 'Coupons',
                      value: activeCouponCount == null
                          ? null
                          : '$activeCouponCount active',
                      onTap: () => context.go('/admin/coupons'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const _SettingsGroupTitle('OPERATIONS'),
                const SizedBox(height: 10),
                _SettingsCard(
                  children: [
                    _SettingsRow(
                      title: 'Time slots and areas',
                      value: null,
                      onTap: () =>
                          context.go('/placeholder/settings-slots-areas'),
                    ),
                    _SettingsRow(
                      title: 'Unassigned alert after',
                      value: unassignedMinutes.isEmpty
                          ? null
                          : '$unassignedMinutes min',
                      onTap: () =>
                          context.go('/placeholder/settings-unassigned-alert'),
                    ),
                    _SettingsRow(
                      title: 'Payments and refunds',
                      onTap: () => context.go('/admin/payments'),
                    ),
                    _SettingsRow(
                      title: 'Reports and audit log',
                      onTap: () => context.go('/admin/reports'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const _SettingsGroupTitle('ADMIN ALERTS'),
                const SizedBox(height: 10),
                _SettingsCard(
                  children: [
                    const _SettingsSwitchRow(
                      title: 'Email alerts',
                      enabled: false,
                    ),
                    const _SettingsSwitchRow(
                      title: 'WhatsApp alerts',
                      enabled: false,
                    ),
                    _SettingsRow(title: 'Recipients', value: recipientCount),
                    _SettingsRow(title: 'Alert log', route: '/admin/alerts'),
                  ],
                ),
                const SizedBox(height: 10),
                const _SettingsGroupTitle('ACCESS AND SECURITY'),
                const SizedBox(height: 10),
                _SettingsCard(
                  children: [
                    const _SettingsRow(
                      title: 'Admin users and roles',
                      route: '/admin/users',
                    ),
                    const _BiometricUnlockSetting(),
                  ],
                ),
              ] else ...[
                if (role == AdminRole.finance) ...[
                  const _SettingsGroupTitle('OPERATIONS'),
                  const SizedBox(height: 10),
                  const _SettingsCard(
                    children: [
                      _SettingsRow(
                        title: 'Payments and refunds',
                        route: '/admin/payments',
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                const _SettingsGroupTitle('ACCESS AND SECURITY'),
                const SizedBox(height: 10),
                const _SettingsCard(children: [_BiometricUnlockSetting()]),
              ],
              const SizedBox(height: 10),
              const _SettingsGroupTitle('APPEARANCE'),
              const SizedBox(height: 10),
              const AppAppearanceSetting(),
              const SizedBox(height: 18),
              OutlinedButton(
                onPressed: () => _confirmLogout(context, ref),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFBE123C),
                  side: const BorderSide(color: Color(0xFFBE123C)),
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Log out',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: adminDanger),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (context.mounted) context.go('/auth/customer');
    } on PlatformException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to clear saved credentials.')),
        );
      }
    }
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({required this.session});

  final AuthSession? session;

  @override
  Widget build(BuildContext context) {
    final name = session?.name?.trim() ?? '';
    final email = session?.email?.trim() ?? '';
    final role = session?.adminRole?.label ?? 'Admin';
    return Container(
      width: double.infinity,
      color: adminPrimary,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Row(
        children: [
          ProfileAvatar(
            name: name,
            imageUrl: session?.avatarUrl,
            radius: 21,
            backgroundColor: Colors.white,
            foregroundColor: adminPrimary,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Settings',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  email.isEmpty ? role : '$role · $email',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFD8E6E8),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroupTitle extends StatelessWidget {
  const _SettingsGroupTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 0),
    child: Text(
      title,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1,
      ),
    ),
  );
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 0; index < children.length; index++) ...[
          children[index],
          if (index != children.length - 1)
            Divider(
              height: 1,
              thickness: 1,
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
        ],
      ],
    ),
  );
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.title, this.value, this.route, this.onTap});

  final String title;
  final String? value;
  final String? route;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final navigate = onTap ?? (route == null ? null : () => context.go(route!));
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: InkWell(
        onTap: navigate,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (value != null && value!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      value!,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
                if (navigate != null) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({required this.title, required this.enabled});

  final String title;
  final bool enabled;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Switch.adaptive(
            value: false,
            onChanged: enabled ? (_) {} : null,
            activeThumbColor: const Color(0xFF047857),
          ),
        ],
      ),
    ),
  );
}

class _BiometricUnlockSetting extends StatefulWidget {
  const _BiometricUnlockSetting();

  @override
  State<_BiometricUnlockSetting> createState() =>
      _BiometricUnlockSettingState();
}

class _BiometricUnlockSettingState extends State<_BiometricUnlockSetting> {
  static const _storage = FlutterSecureStorage();
  static const _key = 'urban_tanker_admin_biometric_unlock';
  final _localAuth = LocalAuthentication();
  bool _enabled = false;
  bool _available = false;

  @override
  void initState() {
    super.initState();
    _loadPreference();
  }

  Future<void> _loadPreference() async {
    try {
      final stored = await _storage.read(key: _key);
      final canAuthenticate =
          await _localAuth.canCheckBiometrics &&
          await _localAuth.isDeviceSupported();
      if (!mounted) return;
      setState(() {
        _enabled = stored == 'true';
        _available = canAuthenticate;
      });
    } on PlatformException {
      if (mounted) setState(() => _available = false);
    }
  }

  Future<void> _setEnabled(bool enabled) async {
    try {
      await _storage.write(key: _key, value: enabled.toString());
      if (mounted) setState(() => _enabled = enabled);
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to update biometric unlock preference.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Biometric unlock',
              style: TextStyle(
                color: Color(0xFF0B3A41),
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Switch.adaptive(
            value: _enabled,
            onChanged: _available ? _setEnabled : null,
            activeThumbColor: const Color(0xFF047857),
          ),
        ],
      ),
    ),
  );
}

String _stringValue(Object? value) {
  if (value is int) return value.toString();
  if (value is String) return value;
  return '';
}

String? _recipientCount(Object? value) {
  if (value is! Map) return null;
  final email = value['emailRecipients'];
  final whatsapp = value['whatsappRecipients'];
  final emailCount = email is List ? email.length : 0;
  final whatsappCount = whatsapp is List ? whatsapp.length : 0;
  final count = emailCount + whatsappCount;
  return count == 0 ? null : '$count recipients';
}
