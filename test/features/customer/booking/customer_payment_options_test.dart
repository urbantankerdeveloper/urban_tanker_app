import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/customer/booking/presentation/customer_payment_options.dart';

void main() {
  test('reads enabled payment methods and prefers online payment', () {
    final options = CustomerPaymentOptions.fromJson({
      'online_payment_enabled': true,
      'wallet_enabled': false,
      'cod_enabled': false,
    });

    expect(options.allows('gateway'), isTrue);
    expect(options.allows('wallet'), isFalse);
    expect(options.allows('cod'), isFalse);
    expect(options.preferredMethod, 'gateway');
  });

  test('rejects payment flags that are absent or not boolean', () {
    expect(
      () => CustomerPaymentOptions.fromJson({
        'online_payment_enabled': true,
        'wallet_enabled': false,
      }),
      throwsFormatException,
    );
  });
}
