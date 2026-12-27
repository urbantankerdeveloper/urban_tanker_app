import 'package:dio/dio.dart';

import '../domain/admin_bookings.dart';
import '../domain/admin_dashboard.dart';
import '../domain/admin_repository.dart';

class ApiAdminRepository implements AdminRepository {
  const ApiAdminRepository(this._dio);

  final Dio _dio;

  @override
  Future<AdminDashboardData> getDashboard({required bool includeAlerts}) async {
    try {
      final summaryResponse = await _dio.get<Object?>(
        '/admin/dashboard-summary',
      );
      final alertsResponse = includeAlerts
          ? await _dio.get<Object?>(
              '/admin/alerts',
              queryParameters: const {'status': 'open'},
            )
          : null;
      final summary = AdminDashboardSummary.fromJson(
        adminJsonMap(summaryResponse.data),
      );
      final alerts = alertsResponse == null
          ? const <AdminActionItem>[]
          : adminJsonRows(alertsResponse.data)
                .map(AdminActionItem.fromJson)
                .where((item) => item.id.isNotEmpty)
                .toList(growable: false);
      return AdminDashboardData(summary: summary, actionItems: alerts);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<AdminFleetData> getFleet() async {
    try {
      final responses = await Future.wait([
        _dio.get<Object?>(
          '/admin/drivers',
          queryParameters: const {'page': 1, 'pageSize': 100},
        ),
        _dio.get<Object?>(
          '/admin/vehicles',
          queryParameters: const {'page': 1, 'pageSize': 100},
        ),
        for (final status in const ['vendor_assigned', 'en_route', 'arrived'])
          _dio.get<Object?>(
            '/admin/orders',
            queryParameters: {'page': 1, 'pageSize': 100, 'status': status},
          ),
        _dio.get<Object?>(
          '/admin/alerts',
          queryParameters: const {'status': 'open'},
        ),
      ]);
      final drivers = adminJsonRows(responses[0].data);
      final vehicles = adminJsonRows(responses[1].data);
      final bookings = [
        for (final response in responses.skip(2).take(3))
          ...adminJsonRows(response.data),
      ];
      final alerts = adminJsonRows(responses.last.data);
      final vehicleById = {
        for (final vehicle in vehicles)
          if (vehicle['id'] is String)
            vehicle['id']! as String:
                _string(vehicle['registration_number']) ?? 'Vehicle',
      };
      final activeBookingByDriver = <String, Map<String, Object?>>{};
      for (final booking in bookings) {
        final driverId = _string(booking['driver_id']);
        if (driverId != null) activeBookingByDriver[driverId] = booking;
      }

      final markers = <AdminFleetMarker>[];
      for (final driver in drivers) {
        final latitude = _coordinate(driver['latitude']);
        final longitude = _coordinate(driver['longitude']);
        final driverId = _string(driver['id']);
        if (latitude == null || longitude == null || driverId == null) continue;
        final booking = activeBookingByDriver[driverId];
        final status = _string(booking?['status']);
        final online = driver['is_online'] == true;
        markers.add(
          AdminFleetMarker(
            id: driverId,
            title:
                (booking == null
                    ? null
                    : vehicleById[_string(booking['vehicle_id'])]) ??
                _string(driver['name']) ??
                'Delivery partner',
            subtitle: booking == null
                ? (online ? 'Available' : 'Offline')
                : '${_string(booking['reference']) ?? 'Active booking'} · ${_string(booking['address_text']) ?? ''}',
            latitude: latitude,
            longitude: longitude,
            status: switch (status) {
              'vendor_assigned' ||
              'en_route' ||
              'arrived' => AdminFleetStatus.onTrip,
              _ when online => AdminFleetStatus.available,
              _ => AdminFleetStatus.offline,
            },
            bookingId: _string(booking?['id']),
          ),
        );
      }

      for (final alert in alerts) {
        final booking = _nestedMap(alert['bookings']);
        final latitude = _coordinate(booking['latitude']);
        final longitude = _coordinate(booking['longitude']);
        final bookingId = _string(alert['booking_id']);
        if (latitude == null || longitude == null || bookingId == null) {
          continue;
        }
        markers.removeWhere((marker) => marker.bookingId == bookingId);
        markers.add(
          AdminFleetMarker(
            id: 'alert-${_string(alert['id']) ?? bookingId}',
            title: 'Problem',
            subtitle:
                _string(booking['reference']) ??
                _string(alert['detail']) ??
                'Delivery needs attention',
            latitude: latitude,
            longitude: longitude,
            status: AdminFleetStatus.problem,
            bookingId: bookingId,
          ),
        );
      }
      return AdminFleetData(markers: markers);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<AdminBookingPage> getBookings({
    required int page,
    required String status,
    String? search,
  }) async {
    final query = <String, Object>{'page': page, 'pageSize': 25};
    if (status == 'unassigned') {
      query['assigned'] = 'false';
    } else if (status != 'all') {
      query['status'] = status;
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    try {
      final response = await _dio.get<Object?>(
        '/admin/orders',
        queryParameters: query,
      );
      return AdminBookingPage.fromJson(adminJsonMap(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<AdminBookingDetail> getBooking(String id) async {
    try {
      final response = await _dio.get<Object?>(
        '/admin/orders/${Uri.encodeComponent(id)}',
      );
      return AdminBookingDetail.fromJson(adminBookingMap(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<List<AdminAssignmentOption>> getEligibleVehicles(
    String bookingId,
  ) async {
    try {
      final response = await _dio.get<Object?>(
        '/admin/orders/${Uri.encodeComponent(bookingId)}/eligible-vehicles',
      );
      return adminJsonRows(response.data)
          .map(AdminAssignmentOption.fromJson)
          .toList(growable: false);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> assignBooking({
    required String bookingId,
    required AdminAssignmentOption assignment,
    String? reason,
  }) async {
    try {
      await _dio.patch<Object?>(
        '/admin/orders/${Uri.encodeComponent(bookingId)}/assignment',
        data: {
          'vendorId': assignment.vendorId,
          'vehicleId': assignment.vehicleId,
          if (assignment.driverId != null) 'driverId': assignment.driverId,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime scheduledFor,
    required String reason,
  }) async {
    try {
      await _dio.patch<Object?>(
        '/admin/orders/${Uri.encodeComponent(bookingId)}/reschedule',
        data: {
          'scheduledFor': scheduledFor.toUtc().toIso8601String(),
          'reason': reason.trim(),
        },
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<AdminDriverContact> getDriverContact(String bookingId) async {
    try {
      final response = await _dio.get<Object?>(
        '/admin/orders/${Uri.encodeComponent(bookingId)}/driver-contact',
      );
      return AdminDriverContact.fromJson(adminJsonMap(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> cancelBooking({
    required String bookingId,
    required String reason,
  }) async {
    try {
      await _dio.post<Object?>(
        '/admin/orders/${Uri.encodeComponent(bookingId)}/cancel',
        data: {'reason': reason.trim()},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> refundPayment({
    required String paymentId,
    required double amountRupees,
  }) async {
    try {
      await _dio.post<Object?>(
        '/payment/payments/${Uri.encodeComponent(paymentId)}/refund',
        data: {'amount': amountRupees},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  AdminRequestFailure _failure(DioException error) {
    final statusCode = error.response?.statusCode;
    final body = error.response?.data;
    final serverMessage = body is Map && body['error'] is String
        ? body['error']! as String
        : null;
    final isOffline =
        error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout;
    return AdminRequestFailure(
      message:
          serverMessage ??
          (isOffline
              ? 'You appear to be offline. Check your connection and retry.'
              : 'The admin request could not be completed. Try again.'),
      permissionDenied: statusCode == 403,
      offline: isOffline,
    );
  }
}

String? _string(Object? value) => value is String ? value : null;

double? _coordinate(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value);
  return null;
}

Map<String, Object?> _nestedMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  return const {};
}
