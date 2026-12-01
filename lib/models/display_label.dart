final _coordinatePair = RegExp(
  r'^-?\d{1,3}(?:\.\d+)?\s*[,/]\s*-?\d{1,3}(?:\.\d+)?$',
);

String? displayEntityLabel(
  Map<String, dynamic> record, {
  required List<String> idKeys,
  required List<String> labelKeys,
  required String relatedKey,
  required List<String> relatedLabelKeys,
}) {
  final id = idKeys.map((key) => record[key]).whereType<Object>().firstOrNull
      ?.toString()
      .trim();
  for (final key in labelKeys) {
    final label = _nonEmptyLabel(record[key]);
    if (label != null && label != id) return label;
  }

  final related = record[relatedKey];
  if (related is Map) {
    for (final key in relatedLabelKeys) {
      final label = _nonEmptyLabel(related[key]);
      if (label != null && label != id) return label;
    }
  } else {
    final label = _nonEmptyLabel(related);
    if (label != null && label != id) return label;
  }
  return null;
}

String? _nonEmptyLabel(Object? value) {
  final label = value?.toString().trim();
  return label == null || label.isEmpty ? null : label;
}

String displayLocationLabel({
  required Iterable<Object?> candidates,
  bool hasCoordinates = false,
  String fallback = 'Not provided',
}) {
  var containsCoordinateText = false;
  for (final candidate in candidates) {
    if (candidate is! String) continue;
    final label = candidate.trim();
    if (label.isEmpty) continue;
    if (_coordinatePair.hasMatch(label)) {
      containsCoordinateText = true;
      continue;
    }
    return label;
  }
  return hasCoordinates || containsCoordinateText
      ? 'Pinned map location'
      : fallback;
}
