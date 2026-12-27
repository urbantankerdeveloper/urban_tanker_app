import 'admin_dashboard.dart';
import 'admin_bookings.dart';

abstract interface class AdminRepository {
  Future<AdminDashboardData> getDashboard({required bool includeAlerts});

  Future<AdminFleetData> getFleet();

  Future<AdminBookingPage> getBookings({
    required int page,
    required String status,
    String? search,
  });

  Future<AdminBookingDetail> getBooking(String id);

  Future<List<AdminAssignmentOption>> getEligibleVehicles(String bookingId);

  Future<void> assignBooking({
    required String bookingId,
    required AdminAssignmentOption assignment,
    String? reason,
  });

  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime scheduledFor,
    required String reason,
  });

  Future<AdminDriverContact> getDriverContact(String bookingId);

  Future<void> cancelBooking({
    required String bookingId,
    required String reason,
  });

  Future<void> refundPayment({
    required String paymentId,
    required double amountRupees,
  });
}

class AdminRequestFailure implements Exception {
  const AdminRequestFailure({
    required this.message,
    this.permissionDenied = false,
    this.offline = false,
  });

  final String message;
  final bool permissionDenied;
  final bool offline;

  @override
  String toString() => message;
}
