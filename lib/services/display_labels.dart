import '../models/display_label.dart';

String displayServiceName(Object? value) {
  if (value is Map) {
    for (final key in const [
      'service_name',
      'serviceName',
      'name',
      'label',
      'title',
    ]) {
      final label = value[key]?.toString().trim();
      if (label != null && label.isNotEmpty) return label;
    }
    value = value['service_code'] ?? value['code'] ?? value['id'];
  }

  final code = value?.toString().trim() ?? '';
  if (code.isEmpty) return '—';
  if (RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  ).hasMatch(code)) {
    return 'Service name unavailable';
  }

  const knownServices = {
    'water_tanker': 'Water tanker',
    'sewage_tanker': 'Sewage tanker',
    'tank_cleaning': 'Tank cleaning',
    'borewell_service': 'Borewell service',
    'emergency_water': 'Emergency water',
    'empty_tanker': 'Empty tanker',
    'drinking_water': 'Drinking water',
    'rmc_mix': 'Ready-mix concrete',
  };
  final known = knownServices[code.toLowerCase()];
  if (known != null) return known;

  final words = code
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceAll(RegExp(r'[_-]+'), ' ')
      .trim()
      .split(RegExp(r'\s+'));
  return words
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
      )
      .join(' ');
}

String displayAssignedEntity({
  required Map record,
  required String idKey,
  required List<String> labelKeys,
  required String relatedKey,
  required List<String> relatedLabelKeys,
}) {
  final id = record[idKey]?.toString().trim();
  return displayEntityLabel(
        Map<String, dynamic>.from(record),
        idKeys: [idKey],
        labelKeys: labelKeys,
        relatedKey: relatedKey,
        relatedLabelKeys: relatedLabelKeys,
      ) ??
      (id == null || id.isEmpty ? 'Unassigned' : 'Assigned');
}

bool isCancelledOrderStatus(Object? status) {
  final value = status?.toString().trim().toLowerCase();
  return value == 'cancelled' ||
      value == 'canceled' ||
      value == 'partially_cancelled' ||
      value == 'partially_canceled';
}
