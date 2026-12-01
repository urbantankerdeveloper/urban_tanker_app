import '../core/formatting/date_time_format.dart';
import '../models/display_label.dart';

String formatRecordDetails(
  Map<String, dynamic> data, {
  Set<String> excludeKeys = const {},
  bool includeIdentifiers = false,
  bool skipNullValues = false,
}) {
  final entries = data.entries.where((entry) {
    return !excludeKeys.contains(entry.key) &&
        (includeIdentifiers || !isRecordIdentifierKey(entry.key)) &&
        !_isCoordinateKey(entry.key) &&
        !_isCoordinateTextLocation(entry.key, entry.value) &&
        !(skipNullValues && entry.value == null);
  }).toList();
  final hasCoordinates = data.entries.any(
    (entry) => _isCoordinateKey(entry.key) && entry.value != null,
  );
  final locationKeys = const [
    'address_text',
    'delivery_address',
    'address',
    'location',
  ];
  final locationEntries = data.entries.where(
    (entry) =>
        locationKeys.contains(_normalizedRecordFieldKey(entry.key)) &&
        !excludeKeys.contains(entry.key) &&
        !(skipNullValues && entry.value == null),
  );
  final locationLabel = displayLocationLabel(
    candidates: locationKeys.expand(
      (key) => locationEntries
          .where((entry) => _normalizedRecordFieldKey(entry.key) == key)
          .map((entry) => entry.value),
    ),
    hasCoordinates: hasCoordinates,
    fallback: '',
  );
  if (locationLabel.isNotEmpty &&
      (locationEntries.isNotEmpty || hasCoordinates)) {
    entries.removeWhere(
      (entry) => locationKeys.contains(_normalizedRecordFieldKey(entry.key)),
    );
    entries.add(MapEntry('Location', locationLabel));
  }
  return entries
      .map(
        (entry) =>
            '${recordFieldLabel(entry.key)}: '
            '${recordFieldValue(entry.value, includeIdentifiers: includeIdentifiers)}',
      )
      .join('\n');
}

bool isRecordIdentifierKey(String key) {
  final normalized = _normalizedRecordFieldKey(key);
  return normalized == 'id' || normalized.endsWith('_id');
}

bool _isCoordinateKey(String key) => const {
  'latitude',
  'longitude',
  'lat',
  'lng',
  'lon',
}.contains(_normalizedRecordFieldKey(key));

bool _isCoordinateTextLocation(String key, Object? value) =>
    const {
      'location',
      'address',
      'address_text',
      'delivery_address',
    }.contains(_normalizedRecordFieldKey(key)) &&
    displayLocationLabel(candidates: [value], fallback: '') ==
        'Pinned map location' &&
    value is String &&
    value.trim().isNotEmpty;

String recordFieldLabel(String key) {
  final normalized = _normalizedRecordFieldKey(key);
  const customLabels = {
    'id': 'Record ID',
    'full_name': 'Name',
    'name': 'Name',
    'contact_name': 'Contact name',
    'business_name': 'Business name',
    'mobile_e164': 'Phone',
    'phone_e164': 'Phone',
    'mobile_number': 'Phone',
    'phone_number': 'Phone',
    'mobile': 'Phone',
    'phone': 'Phone',
    'is_active': 'Active',
    'active': 'Active',
    'is_online': 'Online',
    'is_default': 'Default',
    'verification': 'Approval status',
    'vendor_id': 'Vendor ID',
    'owner_profile_id': 'Owner profile ID',
    'registration_number': 'Registration number',
    'capacity_litres': 'Capacity (litres)',
    'licence_number': 'Licence number',
    'service_zone': 'Service area',
    'address_text': 'Location',
    'customer_type': 'Customer type',
    'quoted_amount_paise': 'Quoted amount (paise)',
    'created_at': 'Created at',
    'updated_at': 'Last updated',
    'created_by': 'Created by',
    'updated_by': 'Updated by',
    'metadata': 'Additional details',
  };
  final custom = customLabels[normalized];
  if (custom != null) return custom;

  if (!key.contains('_') &&
      !RegExp(r'[a-z0-9][A-Z]').hasMatch(key) &&
      key.trim().contains(' ')) {
    return key.trim();
  }

  const acronyms = {'api': 'API', 'e164': 'E.164', 'id': 'ID', 'otp': 'OTP'};
  return normalized
      .split('_')
      .where((word) => word.isNotEmpty)
      .toList()
      .asMap()
      .entries
      .map((entry) {
        final word = entry.value;
        return acronyms[word] ??
            (entry.key == 0
                ? '${word[0].toUpperCase()}${word.substring(1)}'
                : word);
      })
      .join(' ');
}

String _normalizedRecordFieldKey(String key) => key
    .replaceAllMapped(
      RegExp(r'([a-z0-9])([A-Z])'),
      (match) => '${match[1]}_${match[2]}',
    )
    .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
    .toLowerCase();

String recordFieldValue(Object? value, {bool includeIdentifiers = false}) {
  if (value == null) return 'Not provided';
  final compactDateTime = formatCompactDateTimeValue(value);
  if (compactDateTime != null) return compactDateTime;
  if (value is bool) return value ? 'Yes' : 'No';
  if (value is Map) {
    final data = <String, dynamic>{
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
    return formatRecordDetails(
      data,
      includeIdentifiers: includeIdentifiers,
    ).replaceAll('\n', ', ');
  }
  if (value is Iterable) {
    return value
        .map(
          (item) =>
              recordFieldValue(item, includeIdentifiers: includeIdentifiers),
        )
        .join(', ');
  }
  return value.toString();
}
