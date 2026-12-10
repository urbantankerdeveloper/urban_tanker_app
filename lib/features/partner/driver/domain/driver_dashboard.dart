class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.name,
    required this.isActive,
    required this.isOnline,
    required this.verification,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String name;
  final bool isActive;
  final bool isOnline;
  final String verification;
  final double? latitude;
  final double? longitude;

  factory DriverProfile.fromJson(Map<String, Object?> json) => DriverProfile(
    id: _string(json, 'id'),
    name: _string(json, 'name'),
    isActive: json['isActive'] == true,
    isOnline: json['isOnline'] == true,
    verification: _string(json, 'verification'),
    latitude: _number(json['latitude']),
    longitude: _number(json['longitude']),
  );
}

class DriverOrder {
  const DriverOrder({
    required this.id,
    required this.reference,
    required this.service,
    required this.location,
    required this.status,
    required this.amountPaise,
    required this.isAvailable,
    this.scheduledFor,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String reference;
  final String service;
  final String location;
  final String status;
  final int amountPaise;
  final bool isAvailable;
  final DateTime? scheduledFor;
  final double? latitude;
  final double? longitude;

  factory DriverOrder.fromJson(Map<String, Object?> json) {
    final amount = json['amountPaise'];
    if (amount is! num || amount < 0) {
      throw const FormatException('Driver delivery amount is invalid.');
    }
    final scheduled = json['scheduledFor'];
    return DriverOrder(
      id: _string(json, 'id'),
      reference: _string(json, 'reference'),
      service: _string(json, 'service'),
      location: _string(json, 'location'),
      status: _string(json, 'status'),
      amountPaise: amount.toInt(),
      isAvailable: json['isAvailable'] == true,
      scheduledFor: scheduled is String ? DateTime.tryParse(scheduled) : null,
      latitude: _number(json['latitude']),
      longitude: _number(json['longitude']),
    );
  }
}

class DriverDashboard {
  const DriverDashboard({required this.driver, required this.orders});

  final DriverProfile driver;
  final List<DriverOrder> orders;

  factory DriverDashboard.fromJson(Map<String, Object?> json) {
    final driver = json['driver'];
    final orders = json['orders'];
    if (driver is! Map<Object?, Object?> || orders is! List) {
      throw const FormatException('Driver dashboard response is invalid.');
    }
    return DriverDashboard(
      driver: DriverProfile.fromJson(_map(driver)),
      orders: orders
          .map((order) => DriverOrder.fromJson(_map(order)))
          .toList(growable: false),
    );
  }
}

String _string(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Driver field $key is missing.');
  }
  return value;
}

double? _number(Object? value) => value is num ? value.toDouble() : null;

Map<String, Object?> _map(Object? value) {
  if (value is Map<Object?, Object?>) return Map<String, Object?>.from(value);
  throw const FormatException('Driver response row is invalid.');
}
