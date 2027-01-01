class CustomerOrder {
  const CustomerOrder({
    required this.id,
    required this.reference,
    required this.service,
    required this.location,
    required this.amountPaise,
    required this.status,
    this.driverAssigned = false,
    this.scheduledFor,
  });

  final String id;
  final String reference;
  final String service;
  final String location;
  final int amountPaise;
  final String status;
  final bool driverAssigned;
  final DateTime? scheduledFor;

  factory CustomerOrder.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final reference = json['reference'];
    final serviceCode = json['service_code'];
    final location = json['address_text'];
    final status = json['status'];
    final amount = json['quoted_amount_paise'];
    final driverAssigned = json['driver_assigned'];
    if (id is! String ||
        reference is! String ||
        serviceCode is! String ||
        location is! String ||
        status is! String ||
        amount is! num) {
      throw const FormatException('Booking history entry is invalid.');
    }

    final scheduled = json['scheduled_for'];
    return CustomerOrder(
      id: id,
      reference: reference,
      service: _serviceName(serviceCode),
      location: location,
      amountPaise: amount.toInt(),
      status: status,
      driverAssigned: driverAssigned == true,
      scheduledFor: scheduled is String ? DateTime.tryParse(scheduled) : null,
    );
  }
}

class CustomerMembershipPlan {
  const CustomerMembershipPlan({
    required this.id,
    required this.name,
    required this.description,
    required this.amountRupees,
    required this.billingPeriod,
    required this.benefits,
  });

  final String id;
  final String name;
  final String description;
  final double amountRupees;
  final String billingPeriod;
  final List<String> benefits;

  factory CustomerMembershipPlan.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final name = json['name'];
    final description = json['description'];
    final amount = json['amount'];
    final period = json['billing_period'];
    final benefits = json['benefits'];
    if (id is! String ||
        name is! String ||
        description is! String ||
        amount is! num ||
        period is! String) {
      throw const FormatException('Membership plan is invalid.');
    }
    return CustomerMembershipPlan(
      id: id,
      name: name,
      description: description,
      amountRupees: amount.toDouble(),
      billingPeriod: period,
      benefits: benefits is List
          ? benefits.whereType<String>().toList(growable: false)
          : const [],
    );
  }
}

class CustomerMembership {
  const CustomerMembership({
    required this.id,
    required this.status,
    required this.plan,
  });

  final String id;
  final String status;
  final CustomerMembershipPlan plan;

  factory CustomerMembership.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final status = json['status'];
    final plan = json['plan'];
    if (id is! String || status is! String || plan is! Map<Object?, Object?>) {
      throw const FormatException('Membership response is invalid.');
    }
    return CustomerMembership(
      id: id,
      status: status,
      plan: CustomerMembershipPlan.fromJson(_map(plan)),
    );
  }
}

String _serviceName(String code) {
  const knownNames = {
    'water_tanker': 'Water tanker',
    'sewage_tanker': 'Sewage tanker',
    'borewell': 'Borewell',
    'rmc': 'RMC mix',
    'tanker_hire': 'Tanker hire',
  };
  final knownName = knownNames[code];
  if (knownName != null) return knownName;
  return code
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

Map<String, Object?> _map(Map<Object?, Object?> value) {
  if (value is Map<String, Object?>) return value;
  return Map<String, Object?>.from(value);
}
