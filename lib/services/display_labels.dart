import '../models/display_label.dart';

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
