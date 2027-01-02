import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/customer/booking/data/api_customer_repository.dart';
import 'package:urban_tanker_app/features/customer/booking/domain/customer_service.dart';

void main() {
  test('serializes tanker count in the format accepted by booking API', () {
    final draft = BookingDraft(
      service: const CustomerService(
        code: 'water_tanker',
        name: 'Water tanker',
        description: '',
      ),
      location: '12 Lake Road, Bengaluru',
      deliveryDate: DateTime(2026, 12, 10),
      preferredTime: '07:00',
      tankerCount: 2,
    );

    final booking = draft.toBookingJson(
      paymentMethod: 'cod',
      idempotencyKey: 'f28f6a24-e291-4e50-a216-f4e3bd605d49',
    );
    final quote = draft.toQuoteJson();

    expect((booking['services'] as List).single['tankerCount'], '2');
    expect((quote['services'] as List).single['tankerCount'], '2');
  });

  test(
    'loads booking history from the authenticated customer endpoint',
    () async {
      final adapter = _RecordingAdapter([
        '{"rows":[{"id":"booking-1","reference":"UT-1001","service_code":"water_tanker","address_text":"12 Lake Road, Bengaluru","quoted_amount_paise":250000,"status":"en_route","scheduled_for":"2026-12-10T10:00:00Z"}],"nextOffset":null}',
      ]);
      final repository = ApiCustomerRepository(
        Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
          ..httpClientAdapter = adapter,
      );

      final orders = await repository.getOrders();

      expect(orders, hasLength(1));
      expect(orders.single.id, 'booking-1');
      expect(orders.single.service, 'Water tanker');
      expect(orders.single.amountPaise, 250000);
      expect(orders.single.status, 'en_route');
      expect(adapter.requests.single.uri.path, '/api/customer/orders');
      expect(adapter.requests.single.queryParameters, {
        'offset': 0,
        'pageSize': 100,
      });
    },
  );

  test('loads membership plan catalog and current plan responses', () async {
    final adapter = _RecordingAdapter([
      '[{"id":"plan-1","name":"Care","description":"Member pricing","amount":499,"billing_period":"monthly","benefits":["Priority support"]}]',
      '{"id":"membership-1","status":"requested","plan":{"id":"plan-1","name":"Care","description":"Member pricing","amount":499,"billing_period":"monthly","benefits":["Priority support"]}}',
    ]);
    final repository = ApiCustomerRepository(
      Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
        ..httpClientAdapter = adapter,
    );

    final plans = await repository.getMembershipPlans();
    final membership = await repository.getMembership();

    expect(plans.single.name, 'Care');
    expect(plans.single.amountRupees, 499);
    expect(membership?.status, 'requested');
    expect(membership?.plan.id, 'plan-1');
  });

  test('loads saved addresses for booking selection', () async {
    final adapter = _RecordingAdapter([
      '[{"id":"address-1","label":"Home","address":"12 Lake Road","city":"Bengaluru","pincode":"560001","is_default":true}]',
    ]);
    final repository = ApiCustomerRepository(
      Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
        ..httpClientAdapter = adapter,
    );

    final addresses = await repository.getSavedAddresses();

    expect(addresses.single.label, 'Home');
    expect(addresses.single.fullAddress, '12 Lake Road, Bengaluru, 560001');
    expect(addresses.single.isDefault, isTrue);
    expect(adapter.requests.single.uri.path, '/api/customer/addresses');
  });

  test(
    'creates a payment checkout before requesting its Razorpay order',
    () async {
      final adapter = _RecordingAdapter([
        '{"checkoutId":"checkout-1","quote":{"totalPaise":250000}}',
        '{"id":"order-1","amount":250000,"currency":"INR","keyId":"key-1"}',
      ]);
      final repository = ApiCustomerRepository(
        Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
          ..httpClientAdapter = adapter,
      );
      final draft = BookingDraft(
        service: const CustomerService(
          code: 'water_tanker',
          name: 'Water tanker',
          description: '',
        ),
        location: '12 Lake Road, Bengaluru',
        deliveryDate: DateTime(2026, 12, 10),
        preferredTime: '07:00',
      );

      final checkout = await repository.createBookingCheckout(
        draft: draft,
        idempotencyKey: 'f28f6a24-e291-4e50-a216-f4e3bd605d49',
      );
      final order = await repository.createPaymentOrder(checkout.checkoutId);

      expect(checkout.checkoutId, 'checkout-1');
      expect(checkout.amountPaise, 250000);
      expect(order.id, 'order-1');
      expect(adapter.requests.map((request) => request.uri.path), [
        '/api/customer/checkouts',
        '/api/payment/razorpay/order',
      ]);
    },
  );

  test(
    'settles an existing checkout when switching to cash on delivery',
    () async {
      final adapter = _RecordingAdapter([
        '{"id":"booking-1","reference":"UT-1001"}',
      ]);
      final repository = ApiCustomerRepository(
        Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
          ..httpClientAdapter = adapter,
      );

      final booking = await repository.settleCheckoutCashOnDelivery(
        'checkout-1',
      );

      expect(booking.id, 'booking-1');
      expect(booking.reference, 'UT-1001');
      expect(
        adapter.requests.single.uri.path,
        '/api/customer/checkouts/checkout-1/cash-on-delivery',
      );
      expect(adapter.requests.single.method, 'POST');
    },
  );

  test(
    'verifies payment to the created booking and can cancel eligible bookings',
    () async {
      final adapter = _RecordingAdapter([
        '{"verified":true,"orderId":"booking-1","reference":"UT-1001"}',
        '{}',
      ]);
      final repository = ApiCustomerRepository(
        Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
          ..httpClientAdapter = adapter,
      );

      final booking = await repository.verifyPayment(
        orderId: 'order-1',
        paymentId: 'payment-1',
        signature: 'signature',
      );
      await repository.cancelBooking(booking.id);

      expect(booking.id, 'booking-1');
      expect(booking.reference, 'UT-1001');
      expect(adapter.requests.map((request) => request.uri.path), [
        '/api/payment/razorpay/verify',
        '/api/customer/orders/booking-1/status',
      ]);
      expect(adapter.requests.last.method, 'PATCH');
    },
  );
}

class _RecordingAdapter implements HttpClientAdapter {
  _RecordingAdapter(this._responses);

  final List<String> _responses;
  final requests = <RequestOptions>[];
  var _nextResponse = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      _responses[_nextResponse++],
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
