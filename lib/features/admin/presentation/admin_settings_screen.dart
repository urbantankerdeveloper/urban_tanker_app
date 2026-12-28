import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/domain/entities/auth_session.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/admin_management.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminSettingsScreen extends ConsumerWidget {
  const AdminSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(authControllerProvider).asData?.value?.adminRole;
    final links = <(String, String, IconData)>[
      if (role == AdminRole.superAdmin)
        ('Service pricing', '/admin/pricing', Icons.price_change_outlined),
      if (role == AdminRole.superAdmin)
        ('Coupons', '/admin/coupons', Icons.discount_outlined),
      if (role == AdminRole.superAdmin || role == AdminRole.finance)
        ('Payments & payouts', '/admin/payments', Icons.payments_outlined),
      if (role == AdminRole.superAdmin || role == AdminRole.operations)
        ('Alert log', '/admin/alerts', Icons.notifications_active_outlined),
      if (role == AdminRole.superAdmin)
        (
          'Admin users & access requests',
          '/admin/users',
          Icons.manage_accounts_outlined,
        ),
      if (role == AdminRole.superAdmin)
        ('Reports', '/admin/reports', Icons.bar_chart_outlined),
      if (role == AdminRole.superAdmin)
        ('Audit log', '/admin/audit', Icons.fact_check_outlined),
    ];
    return Column(
      children: [
        const AdminPageHeader(
          title: 'Settings',
          subtitle: 'Workspace configuration and management tools',
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              if (links.isNotEmpty) ...[
                const AdminSectionTitle('Management'),
                AdminContentCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      for (var index = 0; index < links.length; index++) ...[
                        _ToolLink(
                          title: links[index].$1,
                          location: links[index].$2,
                          icon: links[index].$3,
                        ),
                        if (index != links.length - 1)
                          const Divider(height: 1, indent: 56),
                      ],
                    ],
                  ),
                ),
              ],
              if (role == AdminRole.superAdmin) ...[
                const SizedBox(height: 18),
                const AdminSectionTitle('Notifications & dispatch'),
                const _DispatchSettingsCard(),
                const SizedBox(height: 10),
                const _NotificationSettingsCard(),
              ],
              const SizedBox(height: 18),
              const AdminSectionTitle('Security'),
              AdminContentCard(
                child: Column(
                  children: [
                    adminActionButton(
                      label: 'Lock workspace',
                      outlined: true,
                      onPressed: () =>
                          context.go('/auth/mpin?mode=unlock&role=admin'),
                    ),
                    const SizedBox(height: 8),
                    adminActionButton(
                      label: 'Sign out',
                      destructive: true,
                      onPressed: () => _signOut(context, ref),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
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

class _DispatchSettingsCard extends ConsumerWidget {
  const _DispatchSettingsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(adminDispatchSettingsProvider);
    return AdminAsyncBody(
      value: settings,
      onRetry: () => ref.invalidate(adminDispatchSettingsProvider),
      builder: (record) => AdminContentCard(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          title: const Text('Manual dispatch assignment'),
          subtitle: const Text(
            'Keep eligible orders in the operations queue for manual assignment.',
          ),
          value: record['manualAssignmentModeEnabled'] == true,
          activeThumbColor: adminPrimary,
          onChanged: (enabled) async {
            try {
              await ref
                  .read(adminManagementRepositoryProvider)
                  .updateDispatchSettings(enabled);
              ref.invalidate(adminDispatchSettingsProvider);
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      adminErrorMessage(
                        error,
                        'Could not update dispatch settings.',
                      ),
                    ),
                  ),
                );
              }
            }
          },
        ),
      ),
    );
  }
}

class _ToolLink extends StatelessWidget {
  const _ToolLink({
    required this.title,
    required this.location,
    required this.icon,
  });

  final String title;
  final String location;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: ListTile(
      leading: Icon(icon, color: adminPrimary),
      title: Text(title, style: const TextStyle(color: adminInk)),
      trailing: const Icon(Icons.chevron_right, color: adminMuted),
      onTap: () => context.go(location),
    ),
  );
}

class _NotificationSettingsCard extends ConsumerWidget {
  const _NotificationSettingsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(adminNotificationSettingsProvider);
    return AdminAsyncBody(
      value: settings,
      onRetry: () => ref.invalidate(adminNotificationSettingsProvider),
      builder: (record) {
        final email = _recipients(record['emailRecipients']);
        final whatsapp = _recipients(record['whatsappRecipients']);
        final minutes = record['unassignedAlertMinutes'];
        return AdminContentCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Unassigned alert after ${minutes ?? '—'} minutes',
                style: const TextStyle(
                  color: adminInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Email: ${email.isEmpty ? 'Not configured' : email.join(', ')}',
                style: const TextStyle(color: adminMuted),
              ),
              const SizedBox(height: 4),
              Text(
                'WhatsApp: ${whatsapp.isEmpty ? 'Not configured' : whatsapp.join(', ')}',
                style: const TextStyle(color: adminMuted),
              ),
              const SizedBox(height: 12),
              adminActionButton(
                label: 'Edit notification settings',
                outlined: true,
                onPressed: () => _editSettings(context, ref, record),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _editSettings(
    BuildContext context,
    WidgetRef ref,
    AdminRecord current,
  ) async {
    final minutesController = TextEditingController(
      text: '${current['unassignedAlertMinutes'] ?? 15}',
    );
    final emailController = TextEditingController(
      text: _recipients(current['emailRecipients']).join(', '),
    );
    final whatsappController = TextEditingController(
      text: _recipients(current['whatsappRecipients']).join(', '),
    );
    try {
      final values = await showDialog<_NotificationSettingsValues>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Notification settings'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: minutesController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Unassigned alert minutes',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: emailController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Email recipients (comma-separated)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: whatsappController,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp recipients in +E.164 format',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final minutes = int.tryParse(minutesController.text.trim());
                final email = _parseList(emailController.text);
                final whatsapp = _parseList(whatsappController.text);
                if (minutes == null || email.isEmpty || whatsapp.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Complete all settings fields.'),
                    ),
                  );
                  return;
                }
                Navigator.pop(
                  context,
                  _NotificationSettingsValues(
                    minutes: minutes,
                    emails: email,
                    whatsapp: whatsapp,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        ),
      );
      if (values == null || !context.mounted) return;
      try {
        await ref
            .read(adminManagementRepositoryProvider)
            .updateNotificationSettings(
              unassignedAlertMinutes: values.minutes,
              emailRecipients: values.emails,
              whatsappRecipients: values.whatsapp,
            );
        ref.invalidate(adminNotificationSettingsProvider);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notification settings saved.')),
          );
        }
      } catch (error) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                adminErrorMessage(
                  error,
                  'Could not save notification settings.',
                ),
              ),
            ),
          );
        }
      }
    } finally {
      minutesController.dispose();
      emailController.dispose();
      whatsappController.dispose();
    }
  }
}

class _NotificationSettingsValues {
  const _NotificationSettingsValues({
    required this.minutes,
    required this.emails,
    required this.whatsapp,
  });

  final int minutes;
  final List<String> emails;
  final List<String> whatsapp;
}

List<String> _recipients(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];

List<String> _parseList(String value) => value
    .split(RegExp(r'[\n,;]+'))
    .map((item) => item.trim())
    .where((item) => item.isNotEmpty)
    .toSet()
    .toList();
