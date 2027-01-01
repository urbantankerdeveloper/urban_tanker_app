class CustomerSavedAddress {
  const CustomerSavedAddress({
    required this.id,
    required this.label,
    required this.address,
    required this.city,
    required this.pincode,
    required this.isDefault,
  });

  factory CustomerSavedAddress.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final label = json['label'];
    final address = json['address'];
    final city = json['city'];
    final pincode = json['pincode'];
    if (id is! String ||
        label is! String ||
        address is! String ||
        city is! String ||
        pincode is! String) {
      throw const FormatException('Saved address response is invalid.');
    }
    return CustomerSavedAddress(
      id: id,
      label: label,
      address: address,
      city: city,
      pincode: pincode,
      isDefault: json['is_default'] == true,
    );
  }

  final String id;
  final String label;
  final String address;
  final String city;
  final String pincode;
  final bool isDefault;

  String get fullAddress => [address, city, pincode]
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty)
      .toSet()
      .join(', ');
}
