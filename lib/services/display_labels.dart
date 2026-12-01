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
