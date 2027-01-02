import 'package:dio/dio.dart';

import '../../../../core/errors/api_failure.dart';
import '../domain/customer_repository.dart';
import '../domain/customer_order.dart';
import '../domain/customer_saved_address.dart';
import '../domain/customer_service.dart';

class ApiCustomerRepository implements CustomerRepository {
  const ApiCustomerRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<CustomerService>> getServices() async {
    final response = await _dio.get<Object?>('/customer/services');
    final rows = response.data;
    if (rows is! List) {
      throw const FormatException('Service catalog response is invalid.');
    }
    return rows
        .map((row) => CustomerService.fromJson(_map(row)))
        .toList(growable: false);
  }

  @override
  Future<List<CustomerOrder>> getOrders() async {
    try {
      final response = await _dio.get<Object?>(
        '/customer/orders',
        queryParameters: const {'offset': 0, 'pageSize': 100},
      );
      final data = _map(response.data);
      final rows = data['rows'];
      if (rows is! List) {
        throw const FormatException('Booking history response is invalid.');
      }
      return rows
          .map((row) => CustomerOrder.fromJson(_map(row)))
          .toList(growable: false);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<List<CustomerSavedAddress>> getSavedAddresses() async {
    try {
      final response = await _dio.get<Object?>('/customer/addresses');
      if (response.data is! List) {
        throw const FormatException('Saved addresses response is invalid.');
      }
      return (response.data! as List)
          .map((address) => CustomerSavedAddress.fromJson(_map(address)))
          .toList(growable: false);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<List<CustomerMembershipPlan>> getMembershipPlans() async {
    try {
      final response = await _dio.get<Object?>('/customer/membership-plans');
      if (response.data is! List) {
        throw const FormatException('Membership plans response is invalid.');
      }
      return (response.data! as List)
          .map((plan) => CustomerMembershipPlan.fromJson(_map(plan)))
          .toList(growable: false);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<CustomerMembership?> getMembership() async {
    try {
      final response = await _dio.get<Object?>('/customer/membership');
      if (response.data == null) return null;
      return CustomerMembership.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> requestMembership(String planId) async {
    try {
      await _dio.post<Object?>(
        '/customer/membership',
        data: {'planId': planId},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> updateMembership(String status) async {
    try {
      await _dio.patch<Object?>(
        '/customer/membership',
        data: {'status': status},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<BookingPhoneVerification> getBookingPhoneVerification() async {
    final response = await _dio.get<Object?>('/customer/phone-verification');
    return BookingPhoneVerification.fromJson(_map(response.data));
  }

  @override
  Future<String> requestBookingPhoneOtp(String phone) async {
    try {
      final response = await _dio.post<Object?>(
        '/auth/guest/request-otp',
        data: {'phone': phone},
      );
      final challengeId = _map(response.data)['challengeId'];
      if (challengeId is! String || challengeId.isEmpty) {
        throw const FormatException('The verification code was not created.');
      }
      return challengeId;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> verifyBookingPhoneOtp({
    required String phone,
    required String challengeId,
    required String code,
  }) async {
    try {
      await _dio.post<Object?>(
        '/auth/guest/verify-phone',
        data: {'phone': phone, 'challengeId': challengeId, 'otp': code},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<BookingQuote> previewQuote(BookingDraft draft) async {
    try {
      final response = await _dio.post<Object?>(
        '/customer/orders/quote-preview',
        data: draft.toQuoteJson(),
      );
      final quote = _map(response.data)['quote'];
      return BookingQuote.fromJson(_map(quote));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<BookingReceipt> placeBooking({
    required BookingDraft draft,
    required String paymentMethod,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        '/customer/orders',
        data: draft.toBookingJson(
          paymentMethod: paymentMethod,
          idempotencyKey: idempotencyKey,
        ),
      );
      return BookingReceipt.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<BookingCheckout> createBookingCheckout({
    required BookingDraft draft,
    required String idempotencyKey,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        '/customer/checkouts',
        data: draft.toBookingJson(
          paymentMethod: 'gateway',
          idempotencyKey: idempotencyKey,
        ),
      );
      return BookingCheckout.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<BookingReceipt> settleCheckoutCashOnDelivery(String checkoutId) async {
    try {
      final response = await _dio.post<Object?>(
        '/customer/checkouts/${Uri.encodeComponent(checkoutId)}/cash-on-delivery',
      );
      return BookingReceipt.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<RazorpayOrder> createPaymentOrder(String checkoutId) async {
    try {
      final response = await _dio.post<Object?>(
        '/payment/razorpay/order',
        data: {'checkoutId': checkoutId},
      );
      return RazorpayOrder.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<BookingReceipt> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        '/payment/razorpay/verify',
        data: {
          'orderId': orderId,
          'paymentId': paymentId,
          'signature': signature,
        },
      );
      final data = _map(response.data);
      final id = data['orderId'];
      final reference = data['reference'];
      if (id is! String || reference is! String) {
        throw const FormatException('Payment confirmation response is invalid.');
      }
      return BookingReceipt(id: id, reference: reference);
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> cancelBooking(String bookingId) async {
    try {
      await _dio.patch<Object?>(
        '/customer/orders/${Uri.encodeComponent(bookingId)}/status',
        data: {
          'status': 'cancelled',
          'reason': 'Cancelled by customer',
        },
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<CustomerTracking> getTracking(String bookingId) async {
    try {
      final response = await _dio.get<Object?>(
        '/customer/orders/${Uri.encodeComponent(bookingId)}/tracking',
      );
      return CustomerTracking.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<String> requestDeliveryOtp(String bookingId) async {
    try {
      final response = await _dio.post<Object?>(
        '/customer/orders/${Uri.encodeComponent(bookingId)}/delivery-otp',
      );
      final code = _map(response.data)['otp'];
      if (code is! String || !RegExp(r'^\d{6}$').hasMatch(code)) {
        throw const FormatException('Delivery verification code is invalid.');
      }
      return code;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> submitRating({
    required String bookingId,
    required int rating,
    String? review,
  }) async {
    try {
      await _dio.post<Object?>(
        '/customer/orders/${Uri.encodeComponent(bookingId)}/rating',
        data: {
          'rating': rating,
          if (review?.trim().isNotEmpty == true) 'review': review!.trim(),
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
  }) async {
    try {
      await _dio.patch<Object?>(
        '/customer/orders/${Uri.encodeComponent(bookingId)}/reschedule',
        data: {'scheduledFor': scheduledFor.toIso8601String()},
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> createSupportRequest({
    required String subject,
    required String message,
  }) async {
    try {
      await _dio.post<Object?>(
        '/support/requests',
        data: {
          'subject': subject,
          'message': message,
          'source': 'customer_app',
        },
      );
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  CustomerRequestException _failure(DioException error) {
    final response = error.response?.data;
    if (response is Map && response['error'] is String) {
      return CustomerRequestException(response['error']! as String);
    }
    final failure = error.error;
    if (failure is ApiFailure) {
      return CustomerRequestException(failure.message);
    }
    return const CustomerRequestException(
      'The booking request could not be completed.',
    );
  }

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    if (value is Map) {
      return Map<String, Object?>.from(value);
    }
    throw const FormatException('The server returned an invalid response.');
  }
}
