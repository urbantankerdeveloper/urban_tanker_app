class VendorVehicle {
  const VendorVehicle({
    required this.id,
    required this.registrationNumber,
    required this.capacityLitres,
    required this.isActive,
    required this.verification,
  });

  final String id;
  final String registrationNumber;
  final int capacityLitres;
  final bool isActive;
  final String verification;

  factory VendorVehicle.fromJson(Map<String, Object?> json) => VendorVehicle(
    id: _requiredString(json, 'id'),
    registrationNumber: _requiredString(json, 'registration_number'),
    capacityLitres: _integer(json['capacity_litres']),
    isActive: json['is_active'] == true,
    verification: json['verification'] is String
        ? json['verification']! as String
        : 'pending',
  );
}

class VendorDriver {
  const VendorDriver({
    required this.id,
    required this.name,
    required this.mobile,
    required this.isActive,
    required this.verification,
  });

  final String id;
  final String name;
  final String mobile;
  final bool isActive;
  final String verification;

  factory VendorDriver.fromJson(Map<String, Object?> json) => VendorDriver(
    id: _requiredString(json, 'id'),
    name: _requiredString(json, 'name'),
    mobile: json['mobile_e164'] is String ? json['mobile_e164']! as String : '',
    isActive: json['is_active'] == true,
    verification: json['verification'] is String
        ? json['verification']! as String
        : 'pending',
  );
}

class VendorOrder {
  const VendorOrder({
    required this.id,
    required this.reference,
    required this.service,
    required this.location,
    required this.amount,
    required this.status,
    this.distanceKm,
    this.vehicle,
    this.driver,
    this.scheduledFor,
  });

  final String id;
  final String reference;
  final String service;
  final String location;
  final String amount;
  final String status;
  final double? distanceKm;
  final String? vehicle;
  final String? driver;
  final DateTime? scheduledFor;

  factory VendorOrder.fromJson(Map<String, Object?> json) {
    final distance = json['distance'];
    final scheduled = json['scheduledFor'];
    return VendorOrder(
      id: _requiredString(json, 'id'),
      reference: _requiredString(json, 'reference'),
      service: _requiredString(json, 'service'),
      location: json['location'] is String ? json['location']! as String : '',
      amount: json['amount'] is String ? json['amount']! as String : '',
      status: _requiredString(json, 'status'),
      distanceKm: distance is num ? distance.toDouble() : null,
      vehicle: json['vehicle'] is String ? json['vehicle']! as String : null,
      driver: json['driver'] is String ? json['driver']! as String : null,
      scheduledFor: scheduled is String ? DateTime.tryParse(scheduled) : null,
    );
  }
}

class VendorDashboard {
  const VendorDashboard({
    required this.orders,
    required this.vehicles,
    required this.drivers,
  });

  final List<VendorOrder> orders;
  final List<VendorVehicle> vehicles;
  final List<VendorDriver> drivers;

  factory VendorDashboard.fromJson(Map<String, Object?> json) =>
      VendorDashboard(
        orders: _list(json['orders'])
            .map(VendorOrder.fromJson)
            .toList(growable: false),
        vehicles: _list(json['vehicles'])
            .map(VendorVehicle.fromJson)
            .toList(growable: false),
        drivers: _list(json['drivers'])
            .map(VendorDriver.fromJson)
            .toList(growable: false),
      );
}

String _requiredString(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Vendor field $key is missing.');
  }
  return value;
}

int _integer(Object? value) {
  if (value is num) return value.toInt();
  return 0;
}

List<Map<String, Object?>> _list(Object? value) {
  if (value is! List) {
    throw const FormatException('Vendor dashboard list is invalid.');
  }
  return value
      .map((item) {
        if (item is Map<String, Object?>) return item;
        if (item is Map) return Map<String, Object?>.from(item);
        throw const FormatException('Vendor dashboard row is invalid.');
      })
      .toList(growable: false);
}
