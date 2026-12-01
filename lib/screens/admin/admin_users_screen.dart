import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_controller.dart';
import '../../core/design_system/design_system.dart';
import '../../services/friendly_error.dart';

enum _AdminUserAction { activate, deactivate, approve, delete }

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({required this.controller, super.key});

  final AppController controller;

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  List<Map<String, dynamic>> _users = const [];
  List<Map<String, dynamic>> _roleUsers = const [];
  List<Map<String, dynamic>> _roleChanges = const [];
  bool _roleManagementEnabled = false;
  bool _showRoleHistory = false;
  bool _loading = true;
  String? _error;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final users = await widget.controller.api.adminUsers();
      final flags = await widget.controller.api.adminRoleFeatureFlags();
      var roleUsers = <Map<String, dynamic>>[];
      var roleChanges = <Map<String, dynamic>>[];
      final roleManagementEnabled = flags['adminRoleManagement'] == true;
      if (roleManagementEnabled) {
        final roleUserPage = await widget.controller.api.roleFeatureUsers(
          page: 1,
        );
        final history = await widget.controller.api.roleChanges(page: 1);
        roleUsers = (roleUserPage['rows'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        roleChanges = (history['rows'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
      }
      if (!mounted) return;
      setState(() {
        _users = users;
        _roleUsers = roleUsers;
        _roleChanges = roleChanges;
        _roleManagementEnabled = roleManagementEnabled;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = friendlyError(error);
        _loading = false;
      });
    }
  }

  Future<void> _showActions(Map<String, dynamic> user) async {
    final id = user['id']?.toString() ?? '';
    final isSelf = id == widget.controller.user?.id;
    final isRejected = user['status'] == 'rejected';
    final isRequest = user['kind'] == 'request';
    final isActive = user['is_active'] == true;
    final name = user['name']?.toString() ?? 'Admin user';
    final action = await showAppBottomSheet<_AdminUserAction>(
      context,
      builder: (sheetContext) => _AdminUserActionSheet(
        name: name,
        actions: [
          if (isRejected) ...[
            _AdminUserAction.activate,
            _AdminUserAction.approve,
          ] else
            isActive ? _AdminUserAction.deactivate : _AdminUserAction.activate,
          if (!isSelf) _AdminUserAction.delete,
        ],
        onSelected: (value) => Navigator.of(sheetContext).pop(value),
      ),
    );
    if (action == null || !mounted) return;
    await _performAction(user, action, isRequest: isRequest);
  }

  Future<void> _performAction(
    Map<String, dynamic> user,
    _AdminUserAction action, {
    required bool isRequest,
  }) async {
    final id = user['id']?.toString() ?? '';
    final name = user['name']?.toString() ?? 'this admin user';
    if (id.isEmpty) return;

    final isRequestAction = isRequest && user['status'] == 'rejected';
    final isRejectedAdmin = !isRequest && user['status'] == 'rejected';
    final prompt = switch (action) {
      _AdminUserAction.activate when isRequestAction =>
        'Reopen $name’s rejected request? It will move back to Approvals.',
      _AdminUserAction.activate when isRejectedAdmin =>
        'Approve and activate $name’s admin account?',
      _AdminUserAction.activate => 'Activate admin access for $name?',
      _AdminUserAction.deactivate => 'Set $name’s admin account inactive?',
      _AdminUserAction.approve =>
        isRequestAction
            ? 'Approve $name’s admin access request? An account setup email will be sent.'
            : 'Approve $name’s admin account?',
      _AdminUserAction.delete =>
        isRequest
            ? 'Delete the rejected request from $name?'
            : 'Delete $name’s admin account? This cannot be undone.',
    };
    final confirmed = await showAppConfirmDialog(
      context,
      title: switch (action) {
        _AdminUserAction.activate => 'Activate admin access?',
        _AdminUserAction.deactivate => 'Set admin inactive?',
        _AdminUserAction.approve => 'Approve admin access?',
        _AdminUserAction.delete => 'Delete admin user?',
      },
      message: prompt,
      confirmLabel: switch (action) {
        _AdminUserAction.activate => 'Activate',
        _AdminUserAction.deactivate => 'Set inactive',
        _AdminUserAction.approve => 'Approve',
        _AdminUserAction.delete => 'Delete',
      },
      destructive:
          action == _AdminUserAction.deactivate ||
          action == _AdminUserAction.delete,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busyId = id);
    try {
      switch (action) {
        case _AdminUserAction.activate:
          if (isRequestAction) {
            await widget.controller.api.reactivateAdminAccessRequest(id);
          } else if (isRejectedAdmin) {
            await widget.controller.api.approveRejectedAdminUser(id);
            await widget.controller.api.setAdminUserActive(id, isActive: true);
          } else {
            await widget.controller.api.setAdminUserActive(id, isActive: true);
          }
        case _AdminUserAction.deactivate:
          await widget.controller.api.setAdminUserActive(id, isActive: false);
        case _AdminUserAction.approve:
          if (isRequestAction) {
            await widget.controller.api.reactivateAdminAccessRequest(id);
            await widget.controller.api.reviewAdminAccessRequest(
              id,
              decision: 'approved',
            );
          } else {
            await widget.controller.api.approveRejectedAdminUser(id);
          }
        case _AdminUserAction.delete:
          await widget.controller.api.deleteAdminUser(
            id,
            kind: isRequest ? 'request' : 'admin',
          );
      }
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      showAppSnack(context, switch (action) {
        _AdminUserAction.activate when isRequestAction =>
          'Request reopened in Approvals.',
        _AdminUserAction.activate => 'Admin access activated for $name.',
        _AdminUserAction.deactivate => 'Admin access set inactive for $name.',
        _AdminUserAction.approve => 'Admin access approved for $name.',
        _AdminUserAction.delete => 'Admin user deleted.',
      }, variant: AppSnackVariant.success);
    } catch (error) {
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      showAppSnack(
        context,
        friendlyError(error),
        variant: AppSnackVariant.error,
      );
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  List<Map<String, dynamic>> get _approvedAdmins => _users
      .where((user) => user['kind'] == 'admin' && user['status'] == 'approved')
      .toList();

  List<Map<String, dynamic>> get _rejectedUsers =>
      _users.where((user) => user['status'] == 'rejected').toList();

  Future<void> _undoRoleChange(Map<String, dynamic> row) async {
    final undoUntil = DateTime.tryParse(row['undo_until']?.toString() ?? '');
    if (undoUntil == null || !DateTime.now().isBefore(undoUntil)) {
      showAppSnack(
        context,
        'The 24-hour undo period has expired.',
        variant: AppSnackVariant.error,
      );
      return;
    }
    final credentialController = TextEditingController();
    final credential = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify your identity'),
        content: TextField(
          controller: credentialController,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password'),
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
    if (credential == null || credential.isEmpty || !mounted) return;
    try {
      final reauth = await widget.controller.api.roleFeatureReauth(
        purpose: 'role-change-undo',
        method: 'password',
        credential: credential,
      );
      final proof = reauth['reauthProof']?.toString();
      if (proof == null || proof.isEmpty) {
        throw StateError('Identity verification failed.');
      }
      await widget.controller.api.undoRoleChange(
        changeId: row['id'].toString(),
        reauthProof: proof,
        expectedVersion: (row['version_after'] as num?)?.toInt() ?? 1,
      );
      await _load();
      if (!mounted) return;
      showAppSnack(
        context,
        'The role change was undone.',
        variant: AppSnackVariant.success,
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(
        context,
        friendlyError(error),
        variant: AppSnackVariant.error,
      );
    }
  }

  Future<void> _showRoleChangeWizard(Map<String, dynamic> user) async {
    final id = user['id']?.toString() ?? '';
    final name = user['name']?.toString() ?? 'User';
    if (id.isEmpty || id == widget.controller.user?.id) return;

    final newRole = await showAppBottomSheet<String>(
      context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Change role',
            style: Theme.of(sheetContext).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpace.sm),
          Text('Choose a role for $name'),
          for (final role in const [
            'customer',
            'vendor',
            'dispatcher',
            'admin',
          ])
            AppListRow(
              title: role[0].toUpperCase() + role.substring(1),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(sheetContext).pop(role),
            ),
        ],
      ),
    );
    if (newRole == null || !mounted) return;

    Map<String, dynamic> preview;
    try {
      preview = await widget.controller.api.roleChangePreview(
        id: id,
        newRole: newRole,
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(
        context,
        friendlyError(error),
        variant: AppSnackVariant.error,
      );
      return;
    }
    if (!mounted) return;
    final openOrders =
        (preview['openOrders'] as List<dynamic>? ?? const []).length;
    final pendingPayments =
        (preview['pendingPayments'] as List<dynamic>? ?? const []).length;
    if (openOrders > 0 || pendingPayments > 0) {
      showAppSnack(
        context,
        'This user has open work. Reassign it before changing their role.',
        variant: AppSnackVariant.error,
      );
      return;
    }

    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reason'),
        content: TextField(
          controller: reasonController,
          maxLines: 3,
          minLines: 3,
          decoration: const InputDecoration(hintText: 'Required reason'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(reasonController.text),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null || reason.trim().length < 3 || !mounted) return;

    final method = await showAppBottomSheet<String>(
      context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppListRow(
            title: 'Password',
            onTap: () => Navigator.of(sheetContext).pop('password'),
          ),
          AppListRow(
            title: 'MPIN',
            onTap: () => Navigator.of(sheetContext).pop('mpin'),
          ),
        ],
      ),
    );
    if (method == null || !mounted) return;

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
    if (credential == null || credential.isEmpty || !mounted) return;

    String identityConfirmation = '';
    if (user['role'] == 'admin' || newRole == 'admin') {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Confirm admin role change'),
          content: Text(
            "Type the user's name or phone to confirm this admin role change.",
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final identityController = TextEditingController();
      identityConfirmation =
          await showDialog<String>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Name or phone'),
              content: TextField(controller: identityController),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(dialogContext).pop(identityController.text),
                  child: const Text('Confirm'),
                ),
              ],
            ),
          ) ??
          '';
      identityController.dispose();
      if (identityConfirmation.isEmpty) return;
    } else {
      final confirmed = await showAppConfirmDialog(
        context,
        title: 'Change role?',
        message: 'Change $name to $newRole?',
        confirmLabel: 'Change role',
      );
      if (!confirmed || !mounted) return;
    }

    try {
      final reauth = await widget.controller.api.roleFeatureReauth(
        purpose: 'role-change',
        method: method,
        credential: credential,
      );
      final proof = reauth['reauthProof']?.toString();
      if (proof == null || proof.isEmpty) {
        throw StateError('Identity verification failed.');
      }
      await widget.controller.api.changeUserRole(
        id: id,
        newRole: newRole,
        reason: reason.trim(),
        reauthProof: proof,
        expectedVersion:
            (preview['version'] as num?)?.toInt() ??
            (user['version'] as num?)?.toInt() ??
            1,
        identityConfirmation: identityConfirmation,
      );
      await _load();
      if (!mounted) return;
      showAppSnack(
        context,
        "The user's role has been changed.",
        variant: AppSnackVariant.success,
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(
        context,
        friendlyError(error),
        variant: AppSnackVariant.error,
      );
    }
  }

  Widget _section(
    String title,
    List<Map<String, dynamic>> users, {
    required bool rejected,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.md),
        child: Text(title, style: Theme.of(context).textTheme.titleMedium),
      ),
      if (users.isEmpty)
        SurfaceCard(
          child: Text(
            rejected
                ? 'There are no rejected admin users.'
                : 'There are no approved admin accounts.',
          ),
        )
      else
        for (final user in users) ...[
          SurfaceCard(
            padding: EdgeInsets.zero,
            child: AppListRow(
              leading: Icon(
                user['kind'] == 'request'
                    ? Icons.person_add_alt_outlined
                    : Icons.admin_panel_settings_outlined,
              ),
              title: user['name']?.toString() ?? 'Admin user',
              subtitle:
                  [user['email']?.toString(), user['phone_e164']?.toString()]
                      .whereType<String>()
                      .where((value) => value.isNotEmpty)
                      .join(' · '),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _AdminStatusChip(
                    user: user,
                    rejected: rejected,
                    onTap:
                        !rejected &&
                            user['is_active'] == true &&
                            _busyId == null
                        ? () => _performAction(
                            user,
                            _AdminUserAction.deactivate,
                            isRequest: false,
                          )
                        : null,
                  ),
                  IconButton(
                    tooltip: 'More options',
                    onPressed: _busyId == null
                        ? () => _showActions(user)
                        : null,
                    icon: const Icon(Icons.more_vert),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
    ],
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Admin Users')),
    body: _loading
        ? const LoadingState(message: 'Loading admin users...')
        : _error != null
        ? ErrorState(error: _error!, message: _error!, onRetry: _load)
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: AppPageInsets.withSafeAreaBottom(
                context,
                AppPageInsets.standard,
              ),
              children: [
                if (_roleManagementEnabled) ...[
                  SurfaceCard(
                    child: Wrap(
                      spacing: AppSpace.sm,
                      children: [
                        ChoiceChip(
                          label: const Text('Users'),
                          selected: !_showRoleHistory,
                          onSelected: (_) =>
                              setState(() => _showRoleHistory = false),
                        ),
                        ChoiceChip(
                          label: const Text('Role changes'),
                          selected: _showRoleHistory,
                          onSelected: (_) =>
                              setState(() => _showRoleHistory = true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  if (!_showRoleHistory)
                    if (_roleUsers.isEmpty)
                      const EmptyState(
                        icon: Icons.people_outline,
                        title: 'No users found.',
                      )
                    else
                      for (final user in _roleUsers) ...[
                        if (user['id']?.toString() !=
                            widget.controller.user?.id)
                          SurfaceCard(
                            padding: EdgeInsets.zero,
                            child: AppListRow(
                              title: user['name']?.toString() ?? 'User',
                              subtitle:
                                  '${user['role'] ?? 'customer'} · ${user['status'] ?? 'active'}',
                              trailing: TextButton(
                                onPressed: () => _showRoleChangeWizard(user),
                                child: const Text('Change role'),
                              ),
                            ),
                          ),
                        const SizedBox(height: AppSpace.sm),
                      ]
                  else if (_roleChanges.isEmpty)
                    const EmptyState(
                      icon: Icons.history,
                      title: 'No role changes.',
                    )
                  else
                    for (final row in _roleChanges) ...[
                      SurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${row['from_role']} → ${row['to_role']}',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(row['reason']?.toString() ?? ''),
                            if (row['undone_at'] == null)
                              TextButton(
                                onPressed: () => _undoRoleChange(row),
                                child: const Text('Undo role change'),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                    ],
                  const SizedBox(height: AppSpace.lg),
                ],
                if (_approvedAdmins.isEmpty && _rejectedUsers.isEmpty)
                  const EmptyState(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'No admin users to display.',
                  )
                else ...[
                  _section('Approved', _approvedAdmins, rejected: false),
                  const SizedBox(height: AppSpace.md),
                  _section('Rejected', _rejectedUsers, rejected: true),
                ],
              ],
            ),
          ),
  );
}

class _AdminUserActionSheet extends StatelessWidget {
  const _AdminUserActionSheet({
    required this.name,
    required this.actions,
    required this.onSelected,
  });

  final String name;
  final List<_AdminUserAction> actions;
  final ValueChanged<_AdminUserAction> onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpace.gutter,
      AppSpace.sm,
      AppSpace.gutter,
      AppSpace.lg,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(name, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpace.md),
        for (final action in actions)
          AppListRow(
            leading: Icon(_actionIcon(action)),
            title: _actionLabel(action),
            onTap: () => onSelected(action),
          ),
        AppListRow(
          leading: const Icon(Icons.close),
          title: 'Cancel',
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );

  static String _actionLabel(_AdminUserAction action) => switch (action) {
    _AdminUserAction.activate => 'Activate',
    _AdminUserAction.deactivate => 'Set inactive',
    _AdminUserAction.approve => 'Approve',
    _AdminUserAction.delete => 'Delete',
  };

  static IconData _actionIcon(_AdminUserAction action) => switch (action) {
    _AdminUserAction.activate => Icons.check_circle_outline,
    _AdminUserAction.deactivate => Icons.pause_circle_outline,
    _AdminUserAction.approve => Icons.verified_outlined,
    _AdminUserAction.delete => Icons.delete_outline,
  };
}

class _AdminStatusChip extends StatelessWidget {
  const _AdminStatusChip({
    required this.user,
    required this.rejected,
    this.onTap,
  });

  final Map<String, dynamic> user;
  final bool rejected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = user['is_active'] == true;
    final label = rejected
        ? 'Rejected'
        : active
        ? 'Active'
        : 'Inactive';
    final tone = rejected
        ? context.colors.danger
        : active
        ? context.colors.success
        : context.colors.neutral;
    final chip = StatusChip(label: label, tone: tone);
    if (onTap == null) return chip;
    return Tooltip(
      message: 'Set inactive',
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.pillBorder,
        child: chip,
      ),
    );
  }
}
