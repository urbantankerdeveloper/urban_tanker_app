import 'package:dio/dio.dart';

import '../../../../core/errors/api_failure.dart';
import '../domain/vendor_dashboard.dart';
import '../domain/vendor_repository.dart';

class ApiVendorRepository implements VendorRepository {
  const ApiVendorRepository(this._dio);

  final Dio _dio;

  @override
  Future<VendorDashboard> getDashboard() async {
    try {
      final response = await _dio.get<Object?>('/vendor/dashboard');
      return VendorDashboard.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> acceptOrder({
    required String orderId,
    required String vehicleId,
    required String driverId,
  }) async {
    await _mutateOrder(orderId, {
      'action': 'accept',
      'vehicleId': vehicleId,
      'driverId': driverId,
    });
  }

  @override
  Future<void> rejectOrder({
    required String orderId,
    required String reason,
  }) async {
    await _mutateOrder(orderId, {'action': 'reject', 'reason': reason});
  }

  @override
  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  }) async {
    await _mutateOrder(orderId, {'action': 'status', 'status': status});
  }

  @override
  Future<void> verifyDelivery({
    required String orderId,
    required String otp,
  }) async {
    try {
      await _dio.post<Object?>(
        '/vendor/orders/${Uri.encodeComponent(orderId)}/delivery/verify',
        data: {'otp': otp},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Future<void> _mutateOrder(String orderId, Map<String, Object?> data) async {
    try {
      await _dio.patch<Object?>(
        '/vendor/orders/${Uri.encodeComponent(orderId)}/transition',
        data: data,
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> addVehicle({
    required String registrationNumber,
    required int capacityLitres,
  }) async {
    try {
      await _dio.post<Object?>(
        '/vendor/vehicles',
        data: {
          'registrationNumber': registrationNumber,
          'capacityLitres': capacityLitres,
          'isActive': true,
        },
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> addDriver({
    required String name,
    required String mobile,
    required String licenceNumber,
  }) async {
    try {
      await _dio.post<Object?>(
        '/vendor/drivers',
        data: {
          'name': name,
          'mobileE164': mobile,
          'licenceNumber': licenceNumber,
          'isActive': false,
        },
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  VendorRequestException _failure(DioException error) {
    final body = error.response?.data;
    if (body is Map && body['error'] is String) {
      return VendorRequestException(body['error']! as String);
    }
    final failure = error.error;
    if (failure is ApiFailure) {
      return VendorRequestException(failure.message);
    }
    return const VendorRequestException(
      'The vendor request could not be completed.',
    );
  }

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException('Vendor response is invalid.');
  }
}

final class VendorRequestException implements Exception {
  const VendorRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}
