import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/vendor/fleet/data/api_vendor_repository.dart';

void main() {
  test(
    'sends vendor order progression and delivery OTP to their API routes',
    () async {
      final adapter = _RecordingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
        ..httpClientAdapter = adapter;
      final repository = ApiVendorRepository(dio);

      await repository.updateOrderStatus(
        orderId: 'booking-1',
        status: 'en_route',
      );
      await repository.updateOrderStatus(
        orderId: 'booking-1',
        status: 'arrived',
      );
      await repository.verifyDelivery(orderId: 'booking-1', otp: '012345');

      expect(adapter.requests.map((request) => request.method), [
        'PATCH',
        'PATCH',
        'POST',
      ]);
      expect(adapter.requests.map((request) => request.uri.path), [
        '/api/vendor/orders/booking-1/transition',
        '/api/vendor/orders/booking-1/transition',
        '/api/vendor/orders/booking-1/delivery/verify',
      ]);
      expect(adapter.requests[0].data, {
        'action': 'status',
        'status': 'en_route',
      });
      expect(adapter.requests[1].data, {
        'action': 'status',
        'status': 'arrived',
      });
      expect(adapter.requests[2].data, {'otp': '012345'});
    },
  );
}

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
