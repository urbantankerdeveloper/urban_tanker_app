class AdminBookingPage {
  const AdminBookingPage({
    required this.rows,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<AdminBookingSummary> rows;
  final int page;
  final int pageSize;
  final int total;

  factory AdminBookingPage.fromJson(Map<String, Object?> json) {
    final rows = json['rows'];
    if (rows is! List) {
      throw const FormatException('Booking list response is invalid.');
    }
    return AdminBookingPage(
      rows: rows
          .map((row) => AdminBookingSummary.fromJson(adminBookingMap(row)))
          .toList(growable: false),
      page: _intValue(json['page']),
      pageSize: _intValue(json['pageSize']),
      total: _intValue(json['total']),
    );
  }
}

class AdminBookingSummary {
  const AdminBookingSummary({
    required this.id,
    required this.reference,
    required this.status,
    required this.serviceCode,
    required this.capacityLitres,
    required this.address,
    required this.scheduledFor,
    required this.amountPaise,
    required this.customerName,
    required this.vendorName,
    required this.createdAt,
  });

  final String id;
  final String reference;
  final String status;
  final String serviceCode;
  final int capacityLitres;
  final String address;
  final DateTime? scheduledFor;
  final int amountPaise;
  final String customerName;
  final String? vendorName;
  final DateTime? createdAt;

  factory AdminBookingSummary.fromJson(Map<String, Object?> json) {
    final profile = _nestedMap(json['profiles']);
    return AdminBookingSummary(
      id: _requiredString(json['id'], 'Booking ID'),
      reference: _string(json['reference']) ?? '',
      status: _string(json['status']) ?? 'unknown',
      serviceCode: _string(json['service_code']) ?? '',
      capacityLitres: _intValue(json['capacity_litres']),
      address: _string(json['address_text']) ?? '',
      scheduledFor: DateTime.tryParse(_string(json['scheduled_for']) ?? ''),
      amountPaise: _intValue(json['quoted_amount_paise']),
      customerName:
          _string(json['customer_name']) ??
          _string(profile['full_name']) ??
          'Customer',
      vendorName:
          _string(json['vendor_name']) ??
          _string(_nestedMap(json['vendors'])['business_name']),
      createdAt: DateTime.tryParse(_string(json['created_at']) ?? ''),
    );
  }
}

class AdminBookingDetail {
  const AdminBookingDetail({
    required this.summary,
    required this.customerPhoneMasked,
    required this.payment,
    required this.driverName,
    required this.vehicleRegistration,
    required this.events,
    required this.notifications,
    required this.vendorId,
    required this.vehicleId,
    required this.driverId,
  });

  final AdminBookingSummary summary;
  final String? customerPhoneMasked;
  final AdminBookingPayment? payment;
  final String? driverName;
  final String? vehicleRegistration;
  final List<AdminBookingEvent> events;
  final List<AdminBookingNotification> notifications;
  final String? vendorId;
  final String? vehicleId;
  final String? driverId;

  String get id => summary.id;
  String get reference => summary.reference;
  String get status => summary.status;

  factory AdminBookingDetail.fromJson(Map<String, Object?> json) {
    final events = _listValue(json['events'])
        .map((event) => AdminBookingEvent.fromJson(adminBookingMap(event)))
        .toList(growable: false);
    final notifications = _listValue(json['notifications'])
        .map(
          (notification) =>
              AdminBookingNotification.fromJson(adminBookingMap(notification)),
        )
        .toList(growable: false);
    final paymentJson = json['payment'];
    return AdminBookingDetail(
      summary: AdminBookingSummary.fromJson(json),
      customerPhoneMasked: _string(json['customer_phone_masked']),
      payment: paymentJson == null
          ? null
          : AdminBookingPayment.fromJson(adminBookingMap(paymentJson)),
      driverName: _string(json['driver_name']),
      vehicleRegistration: _string(json['vehicle_registration']),
      events: events,
      notifications: notifications,
      vendorId: _string(json['vendor_id']),
      vehicleId: _string(json['vehicle_id']),
      driverId: _string(json['driver_id']),
    );
  }
}

class AdminBookingPayment {
  const AdminBookingPayment({
    required this.id,
    required this.amountPaise,
    required this.refundedPaise,
    required this.status,
    required this.method,
    required this.currency,
  });

  final String id;
  final int amountPaise;
  final int refundedPaise;
  final String status;
  final String? method;
  final String currency;

  int get remainingRefundPaise =>
      (amountPaise - refundedPaise).clamp(0, amountPaise);

  factory AdminBookingPayment.fromJson(Map<String, Object?> json) {
    return AdminBookingPayment(
      id: _requiredString(json['id'], 'Payment ID'),
      amountPaise: _intValue(json['amount_paise']),
      refundedPaise: _intValue(json['refunded_paise']),
      status: _string(json['status']) ?? 'unknown',
      method: _string(json['method']),
      currency: _string(json['currency']) ?? 'INR',
    );
  }
}

class AdminBookingEvent {
  const AdminBookingEvent({
    required this.fromStatus,
    required this.toStatus,
    required this.note,
    required this.createdAt,
  });

  final String? fromStatus;
  final String toStatus;
  final String? note;
  final DateTime? createdAt;

  factory AdminBookingEvent.fromJson(Map<String, Object?> json) {
    return AdminBookingEvent(
      fromStatus: _string(json['from_status']),
      toStatus: _string(json['to_status']) ?? 'updated',
      note: _string(json['note']),
      createdAt: DateTime.tryParse(_string(json['created_at']) ?? ''),
    );
  }
}

class AdminBookingNotification {
  const AdminBookingNotification({
    required this.id,
    required this.channel,
    required this.status,
    required this.sentAt,
    required this.failedAt,
  });

  final String id;
  final String channel;
  final String status;
  final DateTime? sentAt;
  final DateTime? failedAt;

  factory AdminBookingNotification.fromJson(Map<String, Object?> json) {
    return AdminBookingNotification(
      id: _requiredString(json['id'], 'Notification ID'),
      channel: _string(json['channel']) ?? 'unknown',
      status: _string(json['status']) ?? 'unknown',
      sentAt: DateTime.tryParse(_string(json['sent_at']) ?? ''),
      failedAt: DateTime.tryParse(_string(json['failed_at']) ?? ''),
    );
  }
}

class AdminAssignmentOption {
  const AdminAssignmentOption({
    required this.vehicleId,
    required this.vendorId,
    required this.driverId,
    required this.registrationNumber,
    required this.vendorName,
    required this.driverName,
    required this.capacityLitres,
    required this.distanceKm,
    required this.eligible,
    required this.reason,
  });

  final String vehicleId;
  final String vendorId;
  final String? driverId;
  final String registrationNumber;
  final String vendorName;
  final String? driverName;
  final int capacityLitres;
  final double? distanceKm;
  final bool eligible;
  final String? reason;

  factory AdminAssignmentOption.fromJson(Map<String, Object?> json) {
    return AdminAssignmentOption(
      vehicleId: _requiredString(json['vehicleId'], 'Vehicle ID'),
      vendorId: _requiredString(json['vendorId'], 'Vendor ID'),
      driverId: _string(json['driverId']),
      registrationNumber: _string(json['registrationNumber']) ?? '',
      vendorName: _string(json['vendorName']) ?? 'Partner',
      driverName: _string(json['driverName']),
      capacityLitres: _intValue(json['capacityLitres']),
      distanceKm: _doubleValue(json['distanceKm']),
      eligible: json['eligible'] == true,
      reason: _string(json['reason']),
    );
  }
}

class AdminDriverContact {
  const AdminDriverContact({required this.name, required this.phone});

  final String name;
  final String phone;

  factory AdminDriverContact.fromJson(Map<String, Object?> json) {
    return AdminDriverContact(
      name: _string(json['name']) ?? 'Delivery partner',
      phone: _requiredString(json['phone'], 'Driver phone'),
    );
  }
}

Map<String, Object?> adminBookingMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  throw const FormatException('Booking response is invalid.');
}

int _intValue(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return 0;
}

double? _doubleValue(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

String? _string(Object? value) => value is String ? value : null;

String _requiredString(Object? value, String field) {
  final result = _string(value);
  if (result == null || result.isEmpty) {
    throw FormatException('$field is missing from the response.');
  }
  return result;
}

Map<String, Object?> _nestedMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  return const {};
}

List<Object?> _listValue(Object? value) => value is List ? value : const [];
