import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/admin_management.dart';
import 'admin_components.dart';
import 'admin_repository_provider.dart';

class AdminPricingScreen extends ConsumerStatefulWidget {
  const AdminPricingScreen({super.key});

  @override
  ConsumerState<AdminPricingScreen> createState() => _AdminPricingScreenState();
}

class _AdminPricingScreenState extends ConsumerState<AdminPricingScreen> {
  int _page = 1;
  String? _busyId;

  @override
  Widget build(BuildContext context) {
    final services = ref.watch(adminServicesProvider(_page));
    return Column(
      children: [
        const AdminPageHeader(
          title: 'Service pricing',
          subtitle: 'Base rates and capacity surcharges',
        ),
        Expanded(
          child: RefreshIndicator(
            color: adminPrimary,
            onRefresh: () async => ref.invalidate(adminServicesProvider(_page)),
            child: AdminAsyncBody(
              value: services,
              onRetry: () => ref.invalidate(adminServicesProvider(_page)),
              builder: (data) => data.rows.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      children: const [
                        AdminContentCard(
                          child: AdminEmptyState(
                            title: 'No services found',
                            detail: 'Service catalog entries will appear here.',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                      itemCount: data.rows.length + 1,
                      itemBuilder: (context, index) {
                        if (index == data.rows.length) {
                          return _pagination(data.total, data.pageSize);
                        }
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _serviceCard(data.rows[index]),
                        );
                      },
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _serviceCard(AdminRecord service) {
    final config = _map(service['config']);
    final options = _stringList(config['capacityOptions']);
    final surcharges = _nestedIntMap(config['optionSurchargesPaise']);
    final capacity = _intMap(surcharges['capacity']);
    final active = service['is_active'] == true;
    return AdminContentCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _string(service['name'], _string(service['code'], 'Service')),
                  style: const TextStyle(
                    color: adminInk,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                active ? 'ACTIVE' : 'INACTIVE',
                style: TextStyle(
                  color: active ? adminSuccess : adminMuted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Text(
            _string(service['description']),
            style: const TextStyle(color: adminMuted),
          ),
          const SizedBox(height: 10),
          Text(
            'Base price  ₹${_rupees(service['base_price_paise'])}',
            style: const TextStyle(
              color: adminInk,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (options.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final option in options)
              Text(
                '$option  ·  +₹${_rupees(capacity[option] ?? 0)}',
                style: const TextStyle(color: adminMuted),
              ),
          ],
          const SizedBox(height: 12),
          adminActionButton(
            label: 'Edit pricing',
            outlined: true,
            onPressed: _busyId == _string(service['id'])
                ? null
                : () => _editPricing(service),
          ),
        ],
      ),
    );
  }

  Widget _pagination(int total, int pageSize) {
    final lastPage = (total / pageSize).ceil().clamp(1, 999999);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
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
                onPressed: _page > 1 ? () => setState(() => _page--) : null,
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
      ),
    );
  }

  Future<void> _editPricing(AdminRecord service) async {
    final config = _map(service['config']);
    final values = await showDialog<_PricingValues>(
      context: context,
      builder: (context) => _PricingEditor(
        basePricePaise: _number(service['base_price_paise']).toInt(),
        capacityOptions: _stringList(config['capacityOptions']),
        surcharges: _nestedIntMap(config['optionSurchargesPaise']),
        effectiveFrom: DateTime.tryParse(_string(config['effectiveFrom'])),
        effectiveTo: DateTime.tryParse(_string(config['effectiveTo'])),
      ),
    );
    if (values == null || !mounted) return;
    final id = _string(service['id']);
    setState(() => _busyId = id);
    try {
      await ref
          .read(adminManagementRepositoryProvider)
          .updatePricing(
            serviceId: id,
            basePricePaise: values.basePricePaise,
            optionSurchargesPaise: values.optionSurchargesPaise,
            effectiveFrom: values.effectiveFrom,
            effectiveTo: values.effectiveTo,
          );
      ref.invalidate(adminServicesProvider(_page));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Pricing updated.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              adminErrorMessage(
                error,
                'Could not update pricing. Please retry.',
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

class _PricingEditor extends StatefulWidget {
  const _PricingEditor({
    required this.basePricePaise,
    required this.capacityOptions,
    required this.surcharges,
    required this.effectiveFrom,
    required this.effectiveTo,
  });

  final int basePricePaise;
  final List<String> capacityOptions;
  final Map<String, Map<String, int>> surcharges;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;

  @override
  State<_PricingEditor> createState() => _PricingEditorState();
}

class _PricingEditorState extends State<_PricingEditor> {
  late final TextEditingController _baseController;
  late final Map<String, TextEditingController> _capacityControllers;
  late DateTime? _effectiveFrom = widget.effectiveFrom;
  late DateTime? _effectiveTo = widget.effectiveTo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _baseController = TextEditingController(
      text: (widget.basePricePaise / 100).toStringAsFixed(2),
    );
    final current = widget.surcharges['capacity'] ?? const <String, int>{};
    _capacityControllers = {
      for (final option in widget.capacityOptions)
        option: TextEditingController(
          text: ((current[option] ?? 0) / 100).toStringAsFixed(2),
        ),
    };
  }

  @override
  void dispose() {
    _baseController.dispose();
    for (final controller in _capacityControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit pricing'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _baseController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Base price (₹)'),
          ),
          for (final entry in _capacityControllers.entries) ...[
            const SizedBox(height: 8),
            TextField(
              controller: entry.value,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: '${entry.key} surcharge (₹)',
              ),
            ),
          ],
          const SizedBox(height: 10),
          _dateButton(
            title: 'Effective from',
            date: _effectiveFrom,
            onSelect: (date) => setState(() => _effectiveFrom = date),
          ),
          _dateButton(
            title: 'Effective to',
            date: _effectiveTo,
            onSelect: (date) => setState(() => _effectiveTo = date),
          ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: adminDanger)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );

  Widget _dateButton({
    required String title,
    required DateTime? date,
    required ValueChanged<DateTime?> onSelect,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: Text(
      date == null ? 'Not set' : _dateLabel(date.toIso8601String()),
    ),
    trailing: const Icon(Icons.calendar_month_outlined),
    onTap: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: date ?? DateTime.now(),
        firstDate: DateTime(2020),
        lastDate: DateTime.now().add(const Duration(days: 3650)),
      );
      if (picked != null) onSelect(picked);
    },
  );

  void _save() {
    final baseRupees = double.tryParse(_baseController.text.trim());
    final capacityPaise = <String, int>{};
    for (final entry in _capacityControllers.entries) {
      final value = double.tryParse(entry.value.text.trim());
      if (value == null || value < 0) {
        setState(() => _error = 'Enter a valid surcharge for each capacity.');
        return;
      }
      capacityPaise[entry.key] = (value * 100).round();
    }
    if (baseRupees == null ||
        baseRupees < 0 ||
        _effectiveFrom != null &&
            _effectiveTo != null &&
            _effectiveFrom!.isAfter(_effectiveTo!)) {
      setState(() => _error = 'Enter a valid base price and date range.');
      return;
    }
    final allSurcharges = <String, Map<String, int>>{
      ...widget.surcharges,
      if (capacityPaise.isNotEmpty) 'capacity': capacityPaise,
    };
    Navigator.pop(
      context,
      _PricingValues(
        basePricePaise: (baseRupees * 100).round(),
        optionSurchargesPaise: allSurcharges,
        effectiveFrom: _effectiveFrom,
        effectiveTo: _effectiveTo,
      ),
    );
  }
}

class _PricingValues {
  const _PricingValues({
    required this.basePricePaise,
    required this.optionSurchargesPaise,
    required this.effectiveFrom,
    required this.effectiveTo,
  });

  final int basePricePaise;
  final Map<String, Map<String, int>> optionSurchargesPaise;
  final DateTime? effectiveFrom;
  final DateTime? effectiveTo;
}

Map<String, Object?> _map(Object? value) =>
    value is Map ? Map<String, Object?>.from(value) : const {};

Map<String, Map<String, int>> _nestedIntMap(Object? value) {
  if (value is! Map) return {};
  return {
    for (final entry in value.entries)
      if (entry.value is Map) entry.key.toString(): _intMap(entry.value),
  };
}

Map<String, int> _intMap(Object? value) {
  if (value is! Map) return {};
  final result = <String, int>{};
  for (final entry in value.entries) {
    final item = entry.value;
    if (item is num) result[entry.key.toString()] = item.toInt();
  }
  return result;
}

List<String> _stringList(Object? value) =>
    value is List ? value.whereType<String>().toList() : const [];

String _string(Object? value, [String fallback = '']) =>
    value is String && value.isNotEmpty ? value : fallback;

num _number(Object? value) => value is num ? value : 0;

String _rupees(Object? value) => (_number(value) / 100).toStringAsFixed(2);

String _dateLabel(String value) {
  final date = DateTime.tryParse(value);
  if (date == null) return 'Not set';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}
