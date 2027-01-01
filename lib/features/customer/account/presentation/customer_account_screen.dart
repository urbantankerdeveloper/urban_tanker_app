import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_appearance_setting.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/profile_avatar.dart';
import '../../../auth/presentation/auth_controller.dart';

class CustomerAccountScreen extends ConsumerWidget {
  const CustomerAccountScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    try {
      await ref.read(authControllerProvider.notifier).signOut();
      if (context.mounted) context.go('/auth/customer');
    } on PlatformException {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to clear saved credentials.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).asData?.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const SizedBox(height: 12),
          ProfileAvatar(
            name: session?.name ?? '',
            imageUrl: session?.avatarUrl,
            radius: 34,
            backgroundColor: AppColors.teal50,
            foregroundColor: AppColors.aqua,
          ),
          const SizedBox(height: 12),
          Text(
            session?.name ?? 'Urban Tanker customer',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (session?.email case final String email) ...[
            const SizedBox(height: 4),
            Text(
              email,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted),
            ),
          ],
          const SizedBox(height: 16),
          const AppAppearanceSetting(),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => context.push<void>('/profile'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit profile'),
          ),
          const SizedBox(height: 24),
          _AccountRow(
            icon: Icons.receipt_long_outlined,
            title: 'My bookings',
            onTap: () => context.push<void>('/customer/bookings'),
          ),
          _AccountRow(
            icon: Icons.card_membership_outlined,
            title: 'Membership plans',
            onTap: () => context.push<void>('/customer/plans'),
          ),
          _AccountRow(
            icon: Icons.notifications_none_rounded,
            title: 'Notifications',
            onTap: () => context.push<void>('/placeholder/notifications'),
          ),
          _AccountRow(
            icon: Icons.help_outline_rounded,
            title: 'Help and support',
            onTap: () => context.push<void>('/support'),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _signOut(context, ref),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign out'),
          ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.surface,
      child: ListTile(
        leading: Icon(icon, color: AppColors.aqua),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
