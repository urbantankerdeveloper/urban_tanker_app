import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/customer/booking/data/api_customer_repository.dart';

void main() {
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
