import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';

final customerPaymentOptionsProvider =
    FutureProvider.autoDispose<CustomerPaymentOptions>((ref) async {
      final response = await ref
          .watch(apiClientProvider)
          .dio
          .get<Object?>('/config/flags');
      return CustomerPaymentOptions.fromJson(response.data);
    });

class CustomerPaymentOptions {
  const CustomerPaymentOptions({
    required this.onlineEnabled,
    required this.walletEnabled,
    required this.codEnabled,
  });

  final bool onlineEnabled;
  final bool walletEnabled;
  final bool codEnabled;

  factory CustomerPaymentOptions.fromJson(Object? payload) {
    if (payload is! Map) {
      throw const FormatException('Payment options response is invalid.');
    }
    bool flag(String key) {
      final value = payload[key];
      if (value is! bool) {
        throw FormatException('Payment option flag "$key" is invalid.');
      }
      return value;
    }

    return CustomerPaymentOptions(
      onlineEnabled: flag('online_payment_enabled'),
      walletEnabled: flag('wallet_enabled'),
      codEnabled: flag('cod_enabled'),
    );
  }

  bool allows(String method) => switch (method) {
    'gateway' => onlineEnabled,
    'wallet' => walletEnabled,
    'cod' => codEnabled,
    _ => false,
  };

  String? get preferredMethod => onlineEnabled
      ? 'gateway'
      : walletEnabled
      ? 'wallet'
      : codEnabled
      ? 'cod'
      : null;
}
