import 'driver_dashboard.dart';

abstract interface class DriverRepository {
  Future<DriverDashboard> getDashboard();

  Future<void> setAvailability(bool isOnline);

  Future<void> acceptOrder({
    required String orderId,
    required String offerId,
  });

  Future<void> rejectOrder({
    required String orderId,
    required String reason,
  });

  Future<void> reportIssue({
    required String orderId,
    required String category,
    required String details,
  });

  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  });

  Future<void> verifyDelivery({required String orderId, required String otp});

  Future<void> updateLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
    String? bookingId,
  });
}

final class DriverRequestException implements Exception {
  const DriverRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}
