import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/notifications/data/app_notification_repository.dart';

void main() {
  test(
    'loads and marks read for vendor, driver, and admin notifications',
    () async {
      final adapter = _RecordingAdapter([
        '{"rows":[{"id":"n-1","event_type":"vendor_order_created","title":"New order","payload":{"bookingId":"booking-1"},"read_at":null,"created_at":"2027-01-01T10:00:00Z"}],"page":1,"pageSize":50,"total":1}',
        '[{"id":"n-2","event_type":"driver_order_offer","title":"New request","payload":{"bookingId":"booking-2"},"read_at":null,"created_at":"2027-01-01T10:00:00Z"}]',
        '[{"id":"n-3","event_type":"booking.created","title":"New booking","payload":{"bookingId":"booking-3"},"read_at":null,"created_at":"2027-01-01T10:00:00Z"}]',
        '{}',
      ]);
      final repository = AppNotificationRepository(
        Dio(BaseOptions(baseUrl: 'https://api.example.test/api'))
          ..httpClientAdapter = adapter,
      );

      final vendorNotifications = await repository.getNotifications(
        UserRole.vendor,
      );
      final driverNotifications = await repository.getNotifications(
        UserRole.deliveryPartner,
      );
      final adminNotifications = await repository.getNotifications(
        UserRole.admin,
      );
      await repository.markAsRead(UserRole.admin, 'n-3');

      expect(vendorNotifications.single.eventType, 'vendor_order_created');
      expect(driverNotifications.single.payload['bookingId'], 'booking-2');
      expect(adminNotifications.single.title, 'New booking');
      expect(adapter.requests.map((request) => request.uri.path), [
        '/api/vendor/notifications',
        '/api/driver/notifications',
        '/api/admin/notifications',
        '/api/admin/notifications/n-3/read',
      ]);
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
