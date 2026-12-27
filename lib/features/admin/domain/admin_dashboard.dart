enum AdminFleetStatus { available, onTrip, problem, offline }

class AdminDashboardSummary {
  const AdminDashboardSummary({
    required this.todayBookings,
    required this.todayRevenuePaise,
    required this.onlineVehicles,
    required this.pendingPartnerApplications,
    required this.openOrderAlerts,
    required this.failedPayments,
    required this.stuckOrders,
  });

  final int todayBookings;
  final int todayRevenuePaise;
  final int onlineVehicles;
  final int pendingPartnerApplications;
  final int openOrderAlerts;
  final int failedPayments;
  final int stuckOrders;

  factory AdminDashboardSummary.fromJson(Map<String, Object?> json) {
    return AdminDashboardSummary(
      todayBookings: _intValue(json['todayBookings']),
      todayRevenuePaise: _intValue(json['todayRevenuePaise']),
      onlineVehicles: _intValue(json['onlineVehicles']),
      pendingPartnerApplications: _intValue(json['pendingPartnerApplications']),
      openOrderAlerts: _intValue(json['openOrderAlerts']),
      failedPayments: _intValue(json['failedPayments']),
      stuckOrders: _intValue(json['stuckOrders']),
    );
  }
}

class AdminActionItem {
  const AdminActionItem({
    required this.id,
    required this.title,
    required this.detail,
    required this.bookingId,
    required this.reference,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String detail;
  final String? bookingId;
  final String? reference;
  final DateTime? updatedAt;

  factory AdminActionItem.fromJson(Map<String, Object?> json) {
    final booking = _asMap(json['bookings']);
    final updatedAt = DateTime.tryParse(_stringValue(json['updated_at']) ?? '');
    return AdminActionItem(
      id: _stringValue(json['id']) ?? _stringValue(json['booking_id']) ?? '',
      title: _stringValue(json['title']) ?? 'Needs attention',
      detail: _stringValue(json['detail']) ?? '',
      bookingId: _stringValue(json['booking_id']),
      reference: _stringValue(booking['reference']),
      updatedAt: updatedAt,
    );
  }
}

class AdminDashboardData {
  const AdminDashboardData({required this.summary, required this.actionItems});

  final AdminDashboardSummary summary;
  final List<AdminActionItem> actionItems;
}

class AdminFleetMarker {
  const AdminFleetMarker({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.latitude,
    required this.longitude,
    required this.status,
    this.bookingId,
  });

  final String id;
  final String title;
  final String subtitle;
  final double latitude;
  final double longitude;
  final AdminFleetStatus status;
  final String? bookingId;
}

class AdminFleetData {
  const AdminFleetData({required this.markers});

  final List<AdminFleetMarker> markers;
}

Map<String, Object?> adminJsonMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  throw const FormatException('Admin response is invalid.');
}

List<Map<String, Object?>> adminJsonRows(Object? value) {
  if (value is List) {
    return value.map(adminJsonMap).toList(growable: false);
  }
  final rows = adminJsonMap(value)['rows'];
  if (rows is List) {
    return rows.map(adminJsonMap).toList(growable: false);
  }
  throw const FormatException('Admin list response is invalid.');
}

int _intValue(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  throw const FormatException('Admin summary response is invalid.');
}

String? _stringValue(Object? value) => value is String ? value : null;

Map<String, Object?> _asMap(Object? value) {
  if (value == null) return const {};
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  return const {};
}
