import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminAuditScreen extends ConsumerStatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  ConsumerState<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends ConsumerState<AdminAuditScreen> {
  final _actionController = TextEditingController();
  final _entityController = TextEditingController();
  int _page = 1;
  String? _action;
  String? _entityType;

  @override
  void dispose() {
    _actionController.dispose();
    _entityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = (page: _page, action: _action, entityType: _entityType);
    final logs = ref.watch(adminAuditLogsProvider(query));
    return Column(
      children: [
        const AdminPageHeader(
          title: 'Audit log',
          subtitle: 'Read-only record of administrative changes',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _actionController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Action filter',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _applyFilters(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _entityController,
                  textInputAction: TextInputAction.search,
                  decoration: const InputDecoration(
                    labelText: 'Entity filter',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _applyFilters(),
                ),
              ),
              IconButton(
                tooltip: 'Apply filters',
                onPressed: _applyFilters,
                icon: const Icon(Icons.search, color: adminPrimary),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async =>
                ref.invalidate(adminAuditLogsProvider(query)),
            child: AdminAsyncBody(
              value: logs,
              onRetry: () => ref.invalidate(adminAuditLogsProvider(query)),
              builder: (data) => data.rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No audit entries',
                            detail:
                                'Administrative actions will be recorded here.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      itemCount: data.rows.length + 1,
                      itemBuilder: (context, index) {
                        if (index == data.rows.length) {
                          final lastPage = (data.total / data.pageSize)
                              .ceil()
                              .clamp(1, 999999);
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Page $_page of $lastPage',
                                style: const TextStyle(color: adminMuted),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Previous page',
                                    onPressed: _page > 1
                                        ? () => setState(() => _page--)
                                        : null,
                                    icon: const Icon(Icons.chevron_left),
                                  ),
                                  IconButton(
                                    tooltip: 'Next page',
                                    onPressed: _page < lastPage
                                        ? () => setState(() => _page++)
                                        : null,
                                    icon: const Icon(Icons.chevron_right),
                                  ),
                                ],
                              ),
                            ],
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _auditCard(data.rows[index]),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _auditCard(Map<String, Object?> entry) => AdminContentCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _text(entry['action'], 'Administrative action'),
          style: const TextStyle(
            color: adminInk,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${_text(entry['entity_type'], 'Entity')} · ${_short(_text(entry['entity_id']))}',
          style: const TextStyle(color: adminMuted),
        ),
        Text(
          'Actor ${_short(_text(entry['actor_id']))} · ${_date(entry['created_at'])}',
          style: const TextStyle(color: adminMuted),
        ),
      ],
    ),
  );

  void _applyFilters() => setState(() {
    _action = _actionController.text.trim().isEmpty
        ? null
        : _actionController.text.trim();
    _entityType = _entityController.text.trim().isEmpty
        ? null
        : _entityController.text.trim();
    _page = 1;
  });
}

String _text(Object? value, [String fallback = '']) =>
    value is String && value.isNotEmpty ? value : fallback;

String _short(String value) =>
    value.length > 16 ? '${value.substring(0, 12)}…' : value;

String _date(Object? value) {
  final date = DateTime.tryParse(_text(value));
  return date == null
      ? 'Date unavailable'
      : DateFormat('dd MMM yyyy, HH:mm').format(date.toLocal());
}
