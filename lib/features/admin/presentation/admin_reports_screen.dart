import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_management.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminReportsScreen extends ConsumerStatefulWidget {
  const AdminReportsScreen({super.key});

  @override
  ConsumerState<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends ConsumerState<AdminReportsScreen> {
  String _type = 'orders';
  DateTime _from = DateTime.now().subtract(const Duration(days: 30));
  DateTime _to = DateTime.now();
  AdminRecord? _report;
  bool _loading = false;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const AdminPageHeader(
        title: 'Reports',
        subtitle: 'Generate and export operational summaries',
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            AdminContentCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AdminSectionTitle('Report parameters'),
                  DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: const InputDecoration(labelText: 'Report'),
                    items: const [
                      DropdownMenuItem(value: 'orders', child: Text('Orders')),
                      DropdownMenuItem(
                        value: 'vendors',
                        child: Text('Vendors'),
                      ),
                      DropdownMenuItem(
                        value: 'revenue',
                        child: Text('Revenue'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _type = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _dateButton(
                          'From',
                          _from,
                          (v) => setState(() => _from = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _dateButton(
                          'To',
                          _to,
                          (v) => setState(() => _to = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  adminActionButton(
                    label: _loading ? 'Generating…' : 'Generate report',
                    onPressed: _loading ? null : _generate,
                  ),
                ],
              ),
            ),
            if (_report != null) ...[
              const SizedBox(height: 16),
              _reportCard(_report!),
            ],
          ],
        ),
      ),
    ],
  );

  Widget _dateButton(
    String title,
    DateTime date,
    ValueChanged<DateTime> onSelect,
  ) => OutlinedButton(
    onPressed: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: date,
        firstDate: DateTime(2020),
        lastDate: DateTime.now(),
      );
      if (picked != null) onSelect(picked);
    },
    child: Text('$title · ${DateFormat('dd MMM yy').format(date)}'),
  );

  Widget _reportCard(AdminRecord report) {
    final rows = adminRecordRows(report['rows']);
    final total = report['total'] is num
        ? (report['total']! as num).toDouble()
        : 0.0;
    return AdminContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AdminSectionTitle('Report results'),
          Text('${rows.length} rows · Total ₹${total.toStringAsFixed(2)}'),
          Text(
            'Generated ${_date(report['generatedAt'])}',
            style: const TextStyle(color: adminMuted),
          ),
          const SizedBox(height: 10),
          adminActionButton(
            label: 'Copy CSV export',
            outlined: true,
            onPressed: () => _copyCsv(rows),
          ),
          const SizedBox(height: 10),
          for (final row in rows.take(30))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _rowSummary(row),
                style: const TextStyle(color: adminInk),
              ),
            ),
          if (rows.length > 30)
            Text(
              '${rows.length - 30} more rows are included in the CSV.',
              style: const TextStyle(color: adminMuted),
            ),
        ],
      ),
    );
  }

  Future<void> _generate() async {
    if (_from.isAfter(_to)) {
      _message('The end date must be on or after the start date.');
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await ref
          .read(adminManagementRepositoryProvider)
          .getReport(type: _type, from: _from, to: _to);
      if (mounted) setState(() => _report = result);
    } catch (error) {
      if (mounted) {
        _message(
          adminErrorMessage(
            error,
            'Could not generate the report. Please retry.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyCsv(List<AdminRecord> rows) async {
    if (rows.isEmpty) {
      _message('There are no rows to export.');
      return;
    }
    final columns = <String>{};
    for (final row in rows) {
      columns.addAll(row.keys);
    }
    final header = columns.toList(growable: false);
    final csv = <String>[
      header.map(_csvCell).join(','),
      for (final row in rows) header.map((key) => _csvCell(row[key])).join(','),
    ].join('\r\n');
    try {
      await Clipboard.setData(ClipboardData(text: csv));
      if (mounted) _message('CSV copied to clipboard.');
    } on PlatformException {
      if (mounted) _message('Could not copy the report CSV.');
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

String _csvCell(Object? value) {
  var text = value is Map || value is List
      ? value.toString()
      : '${value ?? ''}';
  if (RegExp(r'^[\s]*[=+\-@]').hasMatch(text)) text = "'$text";
  return '"${text.replaceAll('"', '""')}"';
}

String _rowSummary(AdminRecord row) {
  final displayKeys = [
    'reference',
    'business_name',
    'service_code',
    'status',
    'booking_count',
    'completed_count',
    'quoted_amount_paise',
  ];
  return displayKeys
      .where((key) => row[key] != null && row[key].toString().isNotEmpty)
      .map((key) {
        final value = row[key];
        return key == 'quoted_amount_paise' && value is num
            ? 'Amount ₹${(value / 100).toStringAsFixed(2)}'
            : '${_title(key)}: $value';
      })
      .join(' · ');
}

String _title(String key) => key
    .split('_')
    .map(
      (part) =>
          part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}',
    )
    .join(' ');

String _date(Object? value) {
  final date = DateTime.tryParse(value is String ? value : '');
  return date == null
      ? 'Not available'
      : DateFormat('dd MMM yyyy, HH:mm').format(date.toLocal());
}
