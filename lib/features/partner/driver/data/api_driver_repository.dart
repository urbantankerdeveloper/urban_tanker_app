import 'package:dio/dio.dart';

import '../../../../core/errors/api_failure.dart';
import '../domain/driver_dashboard.dart';
import '../domain/driver_repository.dart';

class ApiDriverRepository implements DriverRepository {
  const ApiDriverRepository(this._dio);

  final Dio _dio;

  @override
  Future<DriverDashboard> getDashboard() async {
    try {
      final response = await _dio.get<Object?>('/driver/dashboard');
      return DriverDashboard.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> setAvailability(bool isOnline) async {
    try {
      await _dio.patch<Object?>(
        '/driver/availability',
        data: {'isOnline': isOnline},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> acceptOrder({
    required String orderId,
    required String offerId,
  }) async {
    try {
      await _dio.post<Object?>(
        '/driver/orders/${Uri.encodeComponent(orderId)}/accept',
        data: {'offerId': offerId},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> rejectOrder({
    required String orderId,
    required String reason,
  }) async {
    try {
      await _dio.post<Object?>(
        '/driver/orders/${Uri.encodeComponent(orderId)}/reject',
        data: {'reason': reason},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> reportIssue({
    required String orderId,
    required String category,
    required String details,
  }) async {
    try {
      await _dio.post<Object?>(
        '/driver/orders/${Uri.encodeComponent(orderId)}/issues',
        data: {'category': category, 'details': details},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  }) async {
    try {
      await _dio.patch<Object?>(
        '/driver/orders/${Uri.encodeComponent(orderId)}/status',
        data: {'status': status},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> verifyDelivery({
    required String orderId,
    required String otp,
  }) async {
    try {
      await _dio.post<Object?>(
        '/driver/orders/${Uri.encodeComponent(orderId)}/delivery/verify',
        data: {'otp': otp},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
    String? bookingId,
  }) async {
    final data = <String, Object>{'latitude': latitude, 'longitude': longitude};
    if (bookingId != null) {
      data['bookingId'] = bookingId;
    }
    if (accuracy != null) {
      data['accuracy'] = accuracy;
    }

    try {
      await _dio.post<Object?>('/driver/location', data: data);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  DriverRequestException _failure(DioException error) {
    final body = error.response?.data;
    if (body is Map<Object?, Object?> && body['error'] is String) {
      return DriverRequestException(body['error']! as String);
    }
    final failure = error.error;
    if (failure is ApiFailure) {
      return DriverRequestException(failure.message);
    }
    return const DriverRequestException(
      'The delivery partner request could not be completed.',
    );
  }

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException('Driver response is invalid.');
  }
}
