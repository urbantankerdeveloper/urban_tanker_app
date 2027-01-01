import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:urban_tanker_app/app/urban_tanker_app.dart';
import 'package:urban_tanker_app/app/app_router.dart';
import 'package:urban_tanker_app/features/customer/booking/domain/customer_repository.dart';
import 'package:urban_tanker_app/features/customer/booking/domain/customer_order.dart';
import 'package:urban_tanker_app/features/customer/booking/domain/customer_saved_address.dart';
import 'package:urban_tanker_app/features/customer/booking/domain/customer_service.dart';
import 'package:urban_tanker_app/features/customer/booking/presentation/customer_repository_provider.dart';
import 'package:urban_tanker_app/features/auth/data/mock_auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_challenge.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_screen.dart';
import 'package:urban_tanker_app/features/auth/presentation/email_password_screen.dart';
import 'package:urban_tanker_app/features/auth/presentation/mpin_screen.dart';
import 'package:urban_tanker_app/features/auth/presentation/otp_verification_screen.dart';

Future<void> pumpUrbanTankerApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = _testRouter();
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appRouterProvider.overrideWithValue(router),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(allowArbitraryCredentials: true),
        ),
        customerRepositoryProvider.overrideWithValue(_TestCustomerRepository()),
      ],
      child: const UrbanTankerApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

GoRouter _testRouter() => GoRouter(
  initialLocation: '/auth/customer',
  routes: [
    GoRoute(
      path: '/auth/customer',
      builder: (_, _) => const AuthScreen(isPartner: false),
    ),
    GoRoute(
      path: '/auth/password',
      builder: (_, _) => const EmailPasswordScreen(),
    ),
    GoRoute(
      path: '/auth/otp',
      builder: (_, state) => OtpVerificationScreen(
        challenge: state.extra is AuthChallenge
            ? state.extra! as AuthChallenge
            : const AuthChallenge(
                challengeId: 'challenge',
                phoneNumber: '9876543210',
              ),
      ),
    ),
    GoRoute(
      path: '/auth/mpin',
      builder: (_, state) =>
          MpinScreen(mode: MpinMode.setup, role: UserRole.customer),
    ),
    GoRoute(
      path: '/home/customer',
      builder: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('What service do you need today?')),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [Text('Account'), Text('Sign out')],
          ),
        ),
      ),
    ),
  ],
);

class _TestCustomerRepository implements CustomerRepository {
  @override
  Future<List<CustomerOrder>> getOrders() async => const [];

  @override
  Future<List<CustomerSavedAddress>> getSavedAddresses() async => const [];

  @override
  Future<List<CustomerMembershipPlan>> getMembershipPlans() async => const [];

  @override
  Future<CustomerMembership?> getMembership() async => null;

  @override
  Future<void> requestMembership(String planId) async {}

  @override
  Future<void> updateMembership(String status) async {}

  @override
  Future<List<CustomerService>> getServices() async => const [
    CustomerService(
      code: 'water_tanker',
      name: 'Water tanker',
      description: 'Clean water delivery',
    ),
  ];

  @override
  Future<BookingPhoneVerification> getBookingPhoneVerification() async =>
      const BookingPhoneVerification(
        phone: '9876543210',
        verified: true,
        required: false,
      );

  @override
  Future<String> requestBookingPhoneOtp(String phone) async => 'challenge-id';

  @override
  Future<void> verifyBookingPhoneOtp({
    required String phone,
    required String challengeId,
    required String code,
  }) async {}

  @override
  Future<BookingQuote> previewQuote(BookingDraft draft) async =>
      const BookingQuote(
        totalPaise: 10000,
        subtotalPaise: 9000,
        gstPaise: 1000,
        discountPaise: 0,
      );

  @override
  Future<BookingReceipt> placeBooking({
    required BookingDraft draft,
    required String paymentMethod,
    required String idempotencyKey,
  }) async => const BookingReceipt(id: 'test-booking-id', reference: 'UT-TEST');

  @override
  Future<RazorpayOrder> createPaymentOrder(String bookingId) async =>
      const RazorpayOrder(
        id: 'test-payment-order',
        amountPaise: 10000,
        currency: 'INR',
        keyId: 'test-key',
      );

  @override
  Future<void> verifyPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {}

  @override
  Future<CustomerTracking> getTracking(String bookingId) async =>
      CustomerTracking(
        orderId: bookingId,
        status: 'pending_vendor',
        trackingAvailable: false,
      );

  @override
  Future<String> requestDeliveryOtp(String bookingId) async => '123456';

  @override
  Future<void> submitRating({
    required String bookingId,
    required int rating,
    String? review,
  }) async {}

  @override
  Future<void> rescheduleBooking({
    required String bookingId,
    required DateTime scheduledFor,
  }) async {}

  @override
  Future<void> createSupportRequest({
    required String subject,
    required String message,
  }) async {}
}
