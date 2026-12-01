import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_controller.dart';
import '../../core/design_system/design_system.dart';
import '../../models/session.dart';

Future<void> showAdminRoleSwitcher(
  BuildContext context,
  AppController controller,
) async {
  final target = await showAppBottomSheet<WorkspaceRole>(
    context,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'View as another role',
          style: Theme.of(sheetContext).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpace.md),
        for (final role in const [
          WorkspaceRole.customer,
          WorkspaceRole.vendor,
          WorkspaceRole.dispatcher,
        ])
          AppListRow(
            leading: const Icon(Icons.swap_horiz),
            title: role.name[0].toUpperCase() + role.name.substring(1),
            subtitle: 'Open read-only view',
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(sheetContext).pop(role),
          ),
      ],
    ),
  );
  if (target == null || !context.mounted) return;

  final method = await showAppBottomSheet<String>(
    context,
    builder: (sheetContext) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Verify your identity',
          style: Theme.of(sheetContext).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpace.md),
        AppListRow(
          leading: const Icon(Icons.password),
          title: 'Password',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(sheetContext).pop('password'),
        ),
        AppListRow(
          leading: const Icon(Icons.dialpad),
          title: 'MPIN',
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(sheetContext).pop('mpin'),
        ),
      ],
    ),
  );
  if (method == null || !context.mounted) return;

  final credentialController = TextEditingController();
  final credential = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Verify your identity'),
      content: TextField(
        controller: credentialController,
        obscureText: true,
        keyboardType: method == 'mpin'
            ? TextInputType.number
            : TextInputType.visiblePassword,
        decoration: InputDecoration(
          labelText: method == 'password' ? 'Password' : 'MPIN',
        ),
        onSubmitted: (_) =>
            Navigator.of(dialogContext).pop(credentialController.text),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(credentialController.text),
          child: const Text('Continue'),
        ),
      ],
    ),
  );
  credentialController.dispose();
  if (credential == null || credential.isEmpty || !context.mounted) return;
  await controller.startRoleSwitch(
    targetRole: target,
    method: method,
    credential: credential,
  );
  if (!context.mounted) return;
  showAppSnack(
    context,
    controller.successMessage ?? 'You are now viewing as ${target.name}.',
    variant: AppSnackVariant.success,
  );
}

class RoleViewBanner extends StatefulWidget {
  const RoleViewBanner({required this.controller, super.key});

  final AppController controller;

  @override
  State<RoleViewBanner> createState() => _RoleViewBannerState();
}

class _RoleViewBannerState extends State<RoleViewBanner> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      final expiresAt = widget.controller.roleViewExpiresAt;
      if (expiresAt != null &&
          !expiresAt.isAfter(DateTime.now()) &&
          widget.controller.roleViewSwitched) {
        unawaited(widget.controller.stopRoleSwitch(expired: true));
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expiresAt = widget.controller.roleViewExpiresAt;
    final remaining = expiresAt == null
        ? Duration.zero
        : expiresAt.difference(DateTime.now());
    final seconds = remaining.isNegative ? 0 : remaining.inSeconds;
    return Material(
      color: Theme.of(context).colorScheme.primaryContainer,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.md,
            vertical: AppSpace.sm,
          ),
          child: Row(
            children: [
              const Icon(Icons.shield_outlined),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  'Viewing as ${widget.controller.activeRole.name} (Admin session)',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              Text(
                '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              TextButton(
                onPressed: () => widget.controller.stopRoleSwitch(),
                child: const Text('Switch back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
