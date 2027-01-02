class CustomerService {
  const CustomerService({
    required this.code,
    required this.name,
    required this.description,
    this.basePricePaise,
  });

  final String code;
  final String name;
  final String description;
  final int? basePricePaise;

  factory CustomerService.fromJson(Map<String, Object?> json) {
    final code = json['code'];
    final name = json['name'];
    if (code is! String || name is! String) {
      throw const FormatException('Service catalog entry is invalid.');
    }
    final rawPrice = json['base_price_paise'];
    return CustomerService(
      code: code,
      name: name,
      description: json['description'] is String
          ? json['description']! as String
          : '',
      basePricePaise: rawPrice is num ? rawPrice.toInt() : null,
    );
  }
}

class BookingDraft {
  const BookingDraft({
    required this.service,
    required this.location,
    required this.deliveryDate,
    required this.preferredTime,
    this.capacity,
    this.details,
    this.phone,
    this.phoneVerificationChallengeId,
    this.latitude,
    this.longitude,
    this.customerName,
    this.siteType,
    this.priority = false,
    this.tankerCount = 1,
  });

  final CustomerService service;
  final String location;
  final DateTime deliveryDate;
  final String preferredTime;
  final String? capacity;
  final String? details;
  final String? phone;
  final String? phoneVerificationChallengeId;
  final double? latitude;
  final double? longitude;
  final String? customerName;
  final String? siteType;
  final bool priority;
  final int tankerCount;

  Map<String, Object?> toQuoteJson() => {
    'location': location,
    'deliveryDate': _dateOnly(deliveryDate),
    'services': [_serviceJson()],
  };

  Map<String, Object?> toBookingJson({
    required String paymentMethod,
    required String idempotencyKey,
  }) => {
    ...toQuoteJson(),
    'paymentMethod': paymentMethod,
    'idempotencyKey': idempotencyKey,
    if (phone != null) 'phone': phone,
    if (phoneVerificationChallengeId != null)
      'phoneVerificationChallengeId': phoneVerificationChallengeId,
  };

  Map<String, Object?> _serviceJson() => {
    'serviceId': service.code,
    'location': location,
    'deliveryDate': _dateOnly(deliveryDate),
    'preferredTime': preferredTime,
    if (capacity != null && capacity!.isNotEmpty) 'capacity': capacity,
    if (details != null && details!.isNotEmpty) 'details': details,
    if (phone != null) 'phone': phone,
    if (phoneVerificationChallengeId != null)
      'phoneVerificationChallengeId': phoneVerificationChallengeId,
    if (latitude != null && longitude != null) ...{
      'latitude': latitude,
      'longitude': longitude,
    },
    if (customerName != null && customerName!.isNotEmpty)
      'customerName': customerName,
    if (siteType != null && siteType!.isNotEmpty) 'siteType': siteType,
    'priority': priority,
    'tankerCount': tankerCount.toString(),
  };

  static String _dateOnly(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}

class BookingQuote {
  const BookingQuote({
    required this.totalPaise,
    required this.subtotalPaise,
    required this.gstPaise,
    required this.discountPaise,
  });

  final int totalPaise;
  final int subtotalPaise;
  final int gstPaise;
  final int discountPaise;

  factory BookingQuote.fromJson(Map<String, Object?> json) {
    int amount(String key) {
      final value = json[key];
      if (value is! num || !value.isFinite || value < 0) {
        throw const FormatException('Price quote is invalid.');
      }
      return value.toInt();
    }

    return BookingQuote(
      totalPaise: amount('totalPaise'),
      subtotalPaise: amount('subtotalPaise'),
      gstPaise: amount('gstPaise'),
      discountPaise: amount('discountPaise'),
    );
  }
}

class BookingReceipt {
  const BookingReceipt({required this.id, required this.reference});

  final String id;
  final String reference;

  factory BookingReceipt.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final reference = json['reference'];
    if (id is! String || reference is! String) {
      throw const FormatException('Booking response is invalid.');
    }
    return BookingReceipt(id: id, reference: reference);
  }
}

class BookingCheckout {
  const BookingCheckout({required this.checkoutId, required this.amountPaise});

  final String checkoutId;
  final int amountPaise;

  factory BookingCheckout.fromJson(Map<String, Object?> json) {
    final checkoutId = json['checkoutId'];
    final quote = json['quote'];
    if (checkoutId is! String || quote is! Map<Object?, Object?>) {
      throw const FormatException('Booking checkout response is invalid.');
    }
    final amount = quote['totalPaise'];
    if (amount is! num || !amount.isFinite || amount <= 0) {
      throw const FormatException('Booking checkout amount is invalid.');
    }
    return BookingCheckout(checkoutId: checkoutId, amountPaise: amount.toInt());
  }
}

class RazorpayOrder {
  const RazorpayOrder({
    required this.id,
    required this.amountPaise,
    required this.currency,
    required this.keyId,
  });

  final String id;
  final int amountPaise;
  final String currency;
  final String keyId;

  factory RazorpayOrder.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final amount = json['amount'];
    final currency = json['currency'];
    final keyId = json['keyId'];
    if (id is! String ||
        amount is! num ||
        currency is! String ||
        keyId is! String ||
        id.isEmpty ||
        keyId.isEmpty) {
      throw const FormatException('Payment order response is invalid.');
    }
    return RazorpayOrder(
      id: id,
      amountPaise: amount.toInt(),
      currency: currency,
      keyId: keyId,
    );
  }
}

class BookingPhoneVerification {
  const BookingPhoneVerification({
    required this.phone,
    required this.verified,
    required this.required,
    this.challengeId,
  });

  final String phone;
  final bool verified;
  final bool required;
  final String? challengeId;

  factory BookingPhoneVerification.fromJson(Map<String, Object?> json) {
    final phone = json['phone'];
    final verified = json['verified'];
    final required = json['required'];
    final challengeId = json['challengeId'];
    if (phone is! String || verified is! bool || required is! bool) {
      throw const FormatException('Phone verification response is invalid.');
    }
    return BookingPhoneVerification(
      phone: phone,
      verified: verified,
      required: required,
      challengeId: challengeId is String ? challengeId : null,
    );
  }
}

class CustomerTracking {
  const CustomerTracking({
    required this.orderId,
    required this.status,
    required this.trackingAvailable,
    this.latitude,
    this.longitude,
    this.customerLatitude,
    this.customerLongitude,
    this.vehicle,
    this.driver,
    this.driverPhone,
    this.eta,
    this.driverAssigned = false,
  });

  final String orderId;
  final String status;
  final bool trackingAvailable;
  final double? latitude;
  final double? longitude;
  final double? customerLatitude;
  final double? customerLongitude;
  final String? vehicle;
  final String? driver;
  final String? driverPhone;
  final String? eta;
  final bool driverAssigned;

  factory CustomerTracking.fromJson(Map<String, Object?> json) {
    final orderId = json['orderId'];
    final status = json['status'];
    final available = json['trackingAvailable'];
    final driverAssigned = json['driverAssigned'];
    if (orderId is! String || status is! String || available is! bool) {
      throw const FormatException('Tracking response is invalid.');
    }

    double? coordinate(String key) {
      final value = json[key];
      return value is num ? value.toDouble() : null;
    }

    String? text(String key) =>
        json[key] is String ? json[key]! as String : null;

    return CustomerTracking(
      orderId: orderId,
      status: status,
      trackingAvailable: available,
      latitude: coordinate('latitude'),
      longitude: coordinate('longitude'),
      customerLatitude: coordinate('customerLatitude'),
      customerLongitude: coordinate('customerLongitude'),
      vehicle: text('vehicle'),
      driver: text('driver'),
      driverPhone: text('driverPhone'),
      eta: text('eta'),
      driverAssigned: driverAssigned == true,
    );
  }
}
