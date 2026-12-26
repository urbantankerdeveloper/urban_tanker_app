class DriverProfile {
  const DriverProfile({
    required this.id,
    required this.name,
    required this.isActive,
    required this.isOnline,
    required this.verification,
    this.documents = const [],
    this.latitude,
    this.longitude,
  });

  final String id;
  final String name;
  final bool isActive;
  final bool isOnline;
  final String verification;
  final List<DriverDocument> documents;
  final double? latitude;
  final double? longitude;

  factory DriverProfile.fromJson(Map<String, Object?> json) => DriverProfile(
    id: _string(json, 'id'),
    name: _string(json, 'name'),
    isActive: json['isActive'] == true,
    isOnline: json['isOnline'] == true,
    verification: _string(json, 'verification'),
    documents: _documents(json['documents']),
    latitude: _number(json['latitude']),
    longitude: _number(json['longitude']),
  );
}

class DriverDocument {
  const DriverDocument({
    required this.type,
    required this.verification,
    this.expiresOn,
  });

  final String type;
  final String verification;
  final DateTime? expiresOn;

  factory DriverDocument.fromJson(Map<String, Object?> json) => DriverDocument(
    type: _string(json, 'type'),
    verification: _string(json, 'verification'),
    expiresOn: _date(json['expiresOn']),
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
    this.offerId,
    this.offerExpiresAt,
    this.scheduledFor,
    this.vendorName,
    this.pickupAddress,
    this.pickupContact,
    this.customerName,
    this.customerPhone,
    this.dropoffAddress,
    this.paymentMethod,
    this.accessNotes,
    this.capacityLitres,
    this.vehicleRegistration,
    this.vehicleCapacityLitres,
    this.vehicleDocuments = const [],
    this.driverDocuments = const [],
    this.pickupLatitude,
    this.pickupLongitude,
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
  final String? offerId;
  final DateTime? offerExpiresAt;
  final DateTime? scheduledFor;
  final String? vendorName;
  final String? pickupAddress;
  final String? pickupContact;
  final String? customerName;
  final String? customerPhone;
  final String? dropoffAddress;
  final String? paymentMethod;
  final String? accessNotes;
  final int? capacityLitres;
  final String? vehicleRegistration;
  final int? vehicleCapacityLitres;
  final List<DriverDocument> vehicleDocuments;
  final List<DriverDocument> driverDocuments;
  final double? pickupLatitude;
  final double? pickupLongitude;
  final double? latitude;
  final double? longitude;

  factory DriverOrder.fromJson(Map<String, Object?> json) {
    final amount = json['amountPaise'];
    if (amount is! num || amount < 0) {
      throw const FormatException('Driver delivery amount is invalid.');
    }
    final scheduled = json['scheduledFor'];
    final capacity = json['vehicleCapacityLitres'];
    final serviceCapacity = json['capacityLitres'];
    return DriverOrder(
      id: _string(json, 'id'),
      reference: _string(json, 'reference'),
      service: _string(json, 'service'),
      location: _string(json, 'location'),
      status: _string(json, 'status'),
      amountPaise: amount.toInt(),
      isAvailable: json['isAvailable'] == true,
      offerId: _optionalString(json['offerId']),
      offerExpiresAt: _date(json['offerExpiresAt']),
      scheduledFor: _date(scheduled),
      vendorName: _optionalString(json['pickupVendorName']),
      pickupAddress: _optionalString(json['pickupLocation']),
      pickupContact: _optionalString(json['pickupPhone']),
      customerName: _optionalString(json['customerName']),
      customerPhone: _optionalString(json['customerPhone']),
      dropoffAddress: _optionalString(json['location']),
      paymentMethod: _optionalString(json['paymentMethod']),
      accessNotes: _optionalString(json['accessNotes']),
      capacityLitres: serviceCapacity is num ? serviceCapacity.toInt() : null,
      vehicleRegistration: _optionalString(json['vehicleRegistration']),
      vehicleCapacityLitres: capacity is num ? capacity.toInt() : null,
      vehicleDocuments: _documents(json['vehicleDocuments']),
      driverDocuments: _documents(json['driverDocuments']),
      pickupLatitude: _number(json['pickupLatitude']),
      pickupLongitude: _number(json['pickupLongitude']),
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

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

String? _optionalString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

List<DriverDocument> _documents(Object? value) {
  if (value is! List) return const [];
  return value
      .map((document) => DriverDocument.fromJson(_map(document)))
      .toList(growable: false);
}

Map<String, Object?> _map(Object? value) {
  if (value is Map<Object?, Object?>) return Map<String, Object?>.from(value);
  throw const FormatException('Driver response row is invalid.');
}
