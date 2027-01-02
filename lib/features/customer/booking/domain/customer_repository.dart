import 'customer_service.dart';
import 'customer_order.dart';
import 'customer_saved_address.dart';

final class CustomerRequestException implements Exception {
  const CustomerRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class CustomerRepository {
  Future<List<CustomerService>> getServices();

  Future<List<CustomerOrder>> getOrders();

  Future<List<CustomerSavedAddress>> getSavedAddresses();

  Future<List<CustomerMembershipPlan>> getMembershipPlans();

  Future<CustomerMembership?> getMembership();

  Future<void> requestMembership(String planId);

  Future<void> updateMembership(String status);

  Future<BookingPhoneVerification> getBookingPhoneVerification();

  Future<String> requestBookingPhoneOtp(String phone);

  Future<void> verifyBookingPhoneOtp({
    required String phone,
    required String challengeId,
    required String code,
  });

  Future<BookingQuote> previewQuote(BookingDraft draft);

  Future<BookingReceipt> placeBooking({
    required BookingDraft draft,
    required String paymentMethod,
    required String idempotencyKey,
  });

  Future<BookingCheckout> createBookingCheckout({
    required BookingDraft draft,
    required String idempotencyKey,
  });

  Future<BookingReceipt> settleCheckoutCashOnDelivery(String checkoutId);

  Future<RazorpayOrder> createPaymentOrder(String checkoutId);

  Future<BookingReceipt> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  });

  Future<void> cancelBooking(String bookingId);

  Future<CustomerTracking> getTracking(String bookingId);

  Future<String> requestDeliveryOtp(String bookingId);

  Future<void> submitRating({
    required String bookingId,
    required int rating,
    String? review,
  });

  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime scheduledFor,
  });

  Future<void> createSupportRequest({
    required String subject,
    required String message,
  });
}
