import 'vendor_dashboard.dart';

abstract interface class VendorRepository {
  Future<VendorDashboard> getDashboard();

  Future<void> acceptOrder({
    required String orderId,
    required String vehicleId,
    required String driverId,
  });

  Future<void> rejectOrder({required String orderId, required String reason});

  Future<void> updateOrderStatus({
    required String orderId,
    required String status,
  });

  Future<void> verifyDelivery({required String orderId, required String otp});

  Future<void> addVehicle({
    required String registrationNumber,
    required int capacityLitres,
  });

  Future<void> addDriver({
    required String name,
    required String mobile,
    required String licenceNumber,
  });
}
