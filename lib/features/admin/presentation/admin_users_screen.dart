import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_management.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  String? _busyId;

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(adminUsersProvider);
    return Column(
      children: [
        const AdminPageHeader(
          title: 'Admin users',
          subtitle: 'Review access requests and manage role assignments',
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async => ref.invalidate(adminUsersProvider),
            child: AdminAsyncBody(
              value: users,
              onRetry: () => ref.invalidate(adminUsersProvider),
              builder: (rows) => rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No admin accounts',
                            detail: 'Access requests and provisioned accounts will appear here.',
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      children: [
                        for (final row in rows)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _userCard(row),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _userCard(AdminRecord user) {
    final id = _string(user['id']);
    final isRequest = user['kind'] == 'request';
    final status = _string(user['status'], 'pending');
    final isActive = user['is_active'] == true;
    final name = _string(user['name'], 'Admin user');
    return AdminContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    color: adminInk,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _label(status),
                style: TextStyle(
                  color: status == 'approved' ? adminSuccess : adminWarning,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Text(
            _string(user['email']),
            style: const TextStyle(color: adminMuted),
          ),
          if (_string(user['phone_e164']).isNotEmpty)
            Text(
              _maskPhone(_string(user['phone_e164'])),
              style: const TextStyle(color: adminMuted),
            ),
          if (_string(user['reason']).isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              _string(user['reason']),
              style: const TextStyle(color: adminInk),
            ),
          ],
          if (isRequest && status == 'pending') ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: adminActionButton(
                    label: _busyId == id ? 'Reviewing…' : 'Approve',
                    onPressed: _busyId == id
                        ? null
                        : () => _review(id, 'approved'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: adminActionButton(
                    label: 'Reject',
                    outlined: true,
                    destructive: true,
                    onPressed: _busyId == id
                        ? null
                        : () => _review(id, 'rejected'),
                  ),
                ),
              ],
            ),
          ] else if (!isRequest) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _roleValue(user['admin_role']),
              decoration: const InputDecoration(labelText: 'Admin role'),
              items: const [
                DropdownMenuItem(
                  value: 'super_admin',
                  child: Text('Super admin'),
                ),
                DropdownMenuItem(
                  value: 'operations',
                  child: Text('Operations'),
                ),
                DropdownMenuItem(value: 'finance', child: Text('Finance')),
              ],
              onChanged: _busyId == id
                  ? null
                  : (role) {
                      if (role != null && role != user['admin_role']) {
                        _updateRole(id, role);
                      }
                    },
            ),
            const SizedBox(height: 10),
            adminActionButton(
              label: isActive ? 'Deactivate account' : 'Activate account',
              outlined: true,
              destructive: isActive,
              onPressed: _busyId == id
                  ? null
                  : () => _updateStatus(id, !isActive),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _review(String id, String decision) => _run(id, () async {
    await ref
        .read(adminManagementRepositoryProvider)
        .reviewAdminAccessRequest(id, decision);
    ref.invalidate(adminUsersProvider);
  });

  Future<void> _updateRole(String id, String role) => _run(id, () async {
    await ref
        .read(adminManagementRepositoryProvider)
        .updateAdminUserRole(id, role);
    ref.invalidate(adminUsersProvider);
  });

  Future<void> _updateStatus(String id, bool active) => _run(id, () async {
    await ref
        .read(adminManagementRepositoryProvider)
        .updateAdminUserStatus(id, active);
    ref.invalidate(adminUsersProvider);
  });

  Future<void> _run(String id, Future<void> Function() action) async {
    setState(() => _busyId = id);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Admin access updated.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              adminErrorMessage(
                error,
                'Could not update admin access. Please retry.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }
}

String _string(Object? value, [String fallback = '']) =>
    value is String && value.isNotEmpty ? value : fallback;

String _roleValue(Object? value) => switch (value) {
  'super_admin' || 'operations' || 'finance' => value as String,
  _ => 'operations',
};

String _label(String value) => value
    .split(RegExp(r'[_\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _maskPhone(String value) {
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 6) return '••••';
  return '+${digits.substring(0, 2)} ${digits.substring(2, 4)}•••••${digits.substring(digits.length - 3)}';
}
