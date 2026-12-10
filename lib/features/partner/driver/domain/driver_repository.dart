import 'driver_dashboard.dart';

abstract interface class DriverRepository {
  Future<DriverDashboard> getDashboard();

  Future<void> setAvailability(bool isOnline);

  Future<void> acceptOrder(String orderId);

  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  });

  Future<void> verifyDelivery({required String orderId, required String otp});

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
  });
}

final class DriverRequestException implements Exception {
  const DriverRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}
