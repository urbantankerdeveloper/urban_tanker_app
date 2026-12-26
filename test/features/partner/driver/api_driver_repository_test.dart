import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/partner/driver/data/api_driver_repository.dart';

void main() {
  test(
    'loads driver dashboard and sends lifecycle actions to driver APIs',
    () async {
      final adapter = _RecordingAdapter([
        '{"driver":{"id":"driver-1","name":"Driver","isActive":true,"isOnline":false,"verification":"approved"},"orders":[{"id":"order-1","reference":"UT-2001","service":"water_tanker","location":"Bengaluru, Karnataka","status":"vendor_assigned","amountPaise":120000,"isAvailable":true,"offerId":"offer-1","offerExpiresAt":"2099-01-01T00:00:00.000Z"}]}',
        '{}',
        '{}',
        '{}',
        '{}',
        '{}',
        '{}',
        '{}',
        '{}',
      ]);
      final repository = ApiDriverRepository(
        Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
          ..httpClientAdapter = adapter,
      );

      final dashboard = await repository.getDashboard();
      await repository.setAvailability(true);
      await repository.acceptOrder(orderId: 'order-1', offerId: 'offer-1');
      await repository.rejectOrder(
        orderId: 'order-1',
        reason: 'Pickup too far from me',
      );
      await repository.reportIssue(
        orderId: 'order-1',
        category: 'gate_access',
        details: 'Gate is locked.',
      );
      await repository.updateOrderStatus(
        orderId: 'order-1',
        status: 'en_route',
      );
      await repository.updateOrderStatus(orderId: 'order-1', status: 'arrived');
      await repository.verifyDelivery(orderId: 'order-1', otp: '0123');
      await repository.updateLocation(
        latitude: 12.9,
        longitude: 77.5,
        bookingId: 'order-1',
      );

      expect(dashboard.driver.id, 'driver-1');
      expect(dashboard.orders.single.isAvailable, isTrue);
      expect(adapter.requests.map((request) => request.method), [
        'GET',
        'PATCH',
        'POST',
        'POST',
        'POST',
        'PATCH',
        'PATCH',
        'POST',
        'POST',
      ]);
      expect(adapter.requests.map((request) => request.uri.path), [
        '/api/driver/dashboard',
        '/api/driver/availability',
        '/api/driver/orders/order-1/accept',
        '/api/driver/orders/order-1/reject',
        '/api/driver/orders/order-1/issues',
        '/api/driver/orders/order-1/status',
        '/api/driver/orders/order-1/status',
        '/api/driver/orders/order-1/delivery/verify',
        '/api/driver/location',
      ]);
      expect(adapter.requests[1].data, {'isOnline': true});
      expect(adapter.requests[2].data, {'offerId': 'offer-1'});
      expect(adapter.requests[3].data, {'reason': 'Pickup too far from me'});
      expect(adapter.requests[4].data, {
        'category': 'gate_access',
        'details': 'Gate is locked.',
      });
      expect(adapter.requests[5].data, {'status': 'en_route'});
      expect(adapter.requests[6].data, {'status': 'arrived'});
      expect(adapter.requests[7].data, {'otp': '0123'});
      expect(adapter.requests[8].data, {
        'bookingId': 'order-1',
        'latitude': 12.9,
        'longitude': 77.5,
      });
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
