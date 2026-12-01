import '../core/formatting/date_time_format.dart';

class CustomerProfile {
  const CustomerProfile({
    required this.name,
    required this.email,
    required this.phone,
    this.phoneVerified = false,
  });

  final String name;
  final String email;
  final String phone;
  final bool phoneVerified;

  factory CustomerProfile.fromJson(Map<String, dynamic> json) {
    return CustomerProfile(
      name: (json['name'] ?? json['full_name'] ?? 'Urban Tanker customer')
          .toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? json['phone_e164'] ?? '').toString(),
      phoneVerified:
          json['phoneVerified'] == true || json['phone_verified'] == true,
    );
  }
}

class AccountRecord {
  const AccountRecord(this.data);

  final Map<String, dynamic> data;

  String get id => (data['id'] ?? '').toString();
  String get title =>
      (data['title'] ??
              data['label'] ??
              data['business_name'] ??
              data['businessName'] ??
              data['full_name'] ??
              data['fullName'] ??
              data['name'] ??
              data['subject'] ??
              data['code'] ??
              data['reference'] ??
              'Record')
          .toString();
  String get detail =>
      (data['message'] ??
              data['address'] ??
              data['description'] ??
              data['status'] ??
              data['discount_value'] ??
              '')
          .toString();
  String get status => (data['status'] ?? '').toString();
  bool get isDefault => data['is_default'] == true || data['isDefault'] == true;
  double? get latitude => (data['latitude'] as num?)?.toDouble();
  double? get longitude => (data['longitude'] as num?)?.toDouble();
  String? get bookingId =>
      data['bookingId']?.toString() ?? data['booking_id']?.toString();
  String? get response => data['response']?.toString();
  List<Map<String, dynamic>> get timeline => (data['timeline'] is List)
      ? (data['timeline'] as List)
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
      : const [];

  String get offerDetail {
    final discountType = (data['discount_type'] ?? '').toString();
    final discountValue = data['discount_value'];
    final discount = discountType == 'percentage'
        ? '${discountValue ?? 0}% off'
        : discountValue == null
        ? ''
        : '₹$discountValue off';
    final expiry = DateTime.tryParse((data['valid_until'] ?? '').toString());
    final expiryText = expiry == null
        ? ''
        : 'Valid until ${formatCompactDate(expiry)}';
    return [
      discount,
      expiryText,
    ].where((value) => value.isNotEmpty).join(' • ');
  }
}

class CustomerUsage {
  const CustomerUsage({
    required this.deliveries,
    required this.totalSpend,
    required this.averageAmount,
  });

  final int deliveries;
  final double totalSpend;
  final double averageAmount;

  factory CustomerUsage.fromJson(Map<String, dynamic> json) {
    return CustomerUsage(
      deliveries: (json['deliveries'] as num?)?.toInt() ?? 0,
      totalSpend: (json['totalSpend'] as num?)?.toDouble() ?? 0,
      averageAmount: (json['averageAmount'] as num?)?.toDouble() ?? 0,
    );
  }
}
