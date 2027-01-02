import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/theme/app_shad_theme.dart';
import '../core/widgets/placeholder_screen.dart';
import '../features/admin/presentation/admin_dashboard_screen.dart';
import '../features/admin/presentation/admin_live_map_screen.dart';
import '../features/admin/presentation/admin_bookings_screen.dart';
import '../features/admin/presentation/admin_booking_detail_screen.dart';
import '../features/admin/presentation/admin_partners_screen.dart';
import '../features/admin/presentation/admin_partner_detail_screen.dart';
import '../features/admin/presentation/admin_payments_screen.dart';
import '../features/admin/presentation/admin_pricing_screen.dart';
import '../features/admin/presentation/admin_coupons_screen.dart';
import '../features/admin/presentation/admin_settings_screen.dart';
import '../features/admin/presentation/admin_alerts_screen.dart';
import '../features/admin/presentation/admin_users_screen.dart';
import '../features/admin/presentation/admin_reports_screen.dart';
import '../features/admin/presentation/admin_audit_screen.dart';
import '../features/admin/presentation/admin_shell_screen.dart';
import '../features/customer/booking/presentation/customer_booking_screen.dart';
import '../features/customer/home/presentation/customer_home_screen.dart';
import '../features/customer/tracking/presentation/customer_tracking_screen.dart';
import '../features/customer/payment/presentation/customer_payment_screen.dart';
import '../features/customer/account/presentation/customer_account_screen.dart';
import '../features/customer/bookings/presentation/customer_bookings_screen.dart';
import '../features/customer/plans/presentation/customer_plans_screen.dart';
import '../features/customer/support/presentation/support_screen.dart';
import '../features/notifications/presentation/app_notifications_screen.dart';
import '../features/partner/driver/presentation/driver_dashboard_screen.dart';
import '../features/partner/driver/presentation/driver_order_screens.dart';
import '../features/partner/onboarding/presentation/driver_registration_screen.dart';
import '../features/auth/domain/entities/auth_challenge.dart';
import '../features/auth/domain/entities/admin_mfa_challenge.dart';
import '../features/auth/domain/entities/auth_session.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/auth_screen.dart';
import '../features/auth/presentation/admin_mfa_screen.dart';
import '../features/auth/presentation/email_password_screen.dart';
import '../features/auth/presentation/otp_verification_screen.dart';
import '../features/auth/presentation/mpin_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/auth/presentation/signup_screen.dart';
import '../features/auth/presentation/role_picker_screen.dart';
import '../features/vendor/fleet/presentation/vendor_dashboard_screen.dart';
import '../features/profile/presentation/account_profile_screen.dart';
import '../features/public/presentation/landing_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshListenable = _AuthRouterRefresh(ref);
  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final session = ref.read(authControllerProvider).asData?.value;
      final location = state.matchedLocation;

      if (session == null) {
        if (location == '/auth/mpin') return '/auth/customer';
        return location == '/splash' ||
                location == '/' ||
                location.startsWith('/auth')
            ? null
            : '/';
      }

      if ((location.startsWith('/auth') &&
              location != '/auth/mpin' &&
              location != '/auth/role-picker') ||
          location == '/') {
        return session.role == UserRole.admin
            ? '/admin/home'
            : '/home/${session.role.routeSegment}';
      }

      if (location.startsWith('/customer/') &&
          session.role != UserRole.customer) {
        return session.role == UserRole.admin
            ? '/admin/home'
            : '/home/${session.role.routeSegment}';
      }

      if (location.startsWith('/vendor/') && session.role != UserRole.vendor) {
        return session.role == UserRole.admin
            ? '/admin/home'
            : '/home/${session.role.routeSegment}';
      }

      if (location.startsWith('/driver/') &&
          session.role != UserRole.deliveryPartner) {
        return session.role == UserRole.admin
            ? '/admin/home'
            : '/home/${session.role.routeSegment}';
      }

      if (location.startsWith('/admin/')) {
        if (session.role != UserRole.admin) {
          return '/home/${session.role.routeSegment}';
        }
        if (!canAccessAdminRoute(session.adminRole, location)) {
          return '/admin/forbidden';
        }
      }

      if (location.startsWith('/home/')) {
        final requestedRole = userRoleFromRouteSegment(
          state.pathParameters['role'],
        );
        if (requestedRole != session.role) {
          return session.role == UserRole.admin
              ? '/admin/home'
              : '/home/${session.role.routeSegment}';
        }
        if (session.role == UserRole.admin) return '/admin/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(path: '/', builder: (context, state) => const LandingScreen()),
      GoRoute(
        path: '/auth/customer',
        builder: (context, state) => const AuthScreen(isPartner: false),
      ),
      GoRoute(
        path: '/auth/partner',
        redirect: (context, state) => '/auth/customer',
      ),
      GoRoute(
        path: '/auth/password',
        builder: (context, state) => const EmailPasswordScreen(),
      ),
      GoRoute(
        path: '/auth/signup',
        builder: (context, state) => const SignupScreen(),
      ),
      GoRoute(
        path: '/auth/role-picker',
        builder: (context, state) => const RolePickerScreen(),
      ),
      GoRoute(
        path: '/auth/admin-mfa',
        builder: (context, state) {
          final challenge = state.extra;
          if (challenge is! AdminMfaChallenge) {
            return const AuthScreen(isPartner: false);
          }
          return AdminMfaScreen(challenge: challenge);
        },
      ),
      GoRoute(
        path: '/auth/otp',
        builder: (context, state) {
          final challenge = state.extra;
          if (challenge is! AuthChallenge) {
            return const AuthScreen(isPartner: false);
          }
          return OtpVerificationScreen(challenge: challenge);
        },
      ),
      GoRoute(
        path: '/auth/mpin',
        builder: (context, state) => MpinScreen(
          mode: state.uri.queryParameters['mode'] == 'unlock'
              ? MpinMode.unlock
              : MpinMode.setup,
          role:
              userRoleFromRouteSegment(state.uri.queryParameters['role']) ??
              UserRole.customer,
        ),
      ),
      GoRoute(
        path: '/partner/register-driver',
        builder: (context, state) => const DriverRegistrationScreen(),
      ),
      GoRoute(
        path: '/home/:role',
        builder: (context, state) {
          final role = userRoleFromRouteSegment(state.pathParameters['role']);
          final resolvedRole = role ?? UserRole.customer;
          return switch (resolvedRole) {
            UserRole.customer => const CustomerHomeScreen(),
            UserRole.vendor => const VendorDashboardScreen(),
            UserRole.deliveryPartner => ShadTheme(
              data: Theme.of(context).brightness == Brightness.dark
                  ? AppShadTheme.partnerDark
                  : AppShadTheme.partner,
              child: const DriverDashboardScreen(),
            ),
            UserRole.admin => const AdminWorkspaceScreen(
              title: 'Dashboard',
              description: 'Admin workspace',
            ),
          };
        },
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const AccountProfileScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) =>
            AdminShellScreen(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/admin/home',
            builder: (context, state) {
              final session = ref.read(authControllerProvider).asData?.value;
              if (session?.adminRole == null) {
                return const AdminWorkspaceScreen(
                  title: 'Admin account',
                  description: 'Your account is ready, but administrative permissions have not been assigned.',
                );
              }
              return const AdminDashboardScreen();
            },
          ),
          GoRoute(
            path: '/admin/live-map',
            builder: (context, state) => const AdminLiveMapScreen(),
          ),
          GoRoute(
            path: '/admin/bookings',
            builder: (context, state) => const AdminBookingsScreen(),
          ),
          GoRoute(
            path: '/admin/bookings/:bookingId',
            builder: (context, state) => AdminBookingDetailScreen(
              bookingId: state.pathParameters['bookingId']!,
            ),
          ),
          GoRoute(
            path: '/admin/partners',
            builder: (context, state) => const AdminPartnersScreen(),
          ),
          GoRoute(
            path: '/admin/partners/:type/:id',
            builder: (context, state) => AdminPartnerDetailScreen(
              type: state.pathParameters['type']!,
              id: state.pathParameters['id']!,
            ),
          ),
          GoRoute(
            path: '/admin/settings',
            builder: (context, state) => const AdminSettingsScreen(),
          ),
          GoRoute(
            path: '/admin/payments',
            builder: (context, state) => const AdminPaymentsScreen(),
          ),
          GoRoute(
            path: '/admin/pricing',
            builder: (context, state) => const AdminPricingScreen(),
          ),
          GoRoute(
            path: '/admin/coupons',
            builder: (context, state) => const AdminCouponsScreen(),
          ),
          GoRoute(
            path: '/admin/alerts',
            builder: (context, state) => const AdminAlertsScreen(),
          ),
          GoRoute(
            path: '/admin/notifications',
            builder: (context, state) => const AppNotificationsScreen(),
          ),
          GoRoute(
            path: '/admin/users',
            builder: (context, state) => const AdminUsersScreen(),
          ),
          GoRoute(
            path: '/admin/reports',
            builder: (context, state) => const AdminReportsScreen(),
          ),
          GoRoute(
            path: '/admin/audit',
            builder: (context, state) => const AdminAuditScreen(),
          ),
          GoRoute(
            path: '/admin/forbidden',
            builder: (context, state) => const AdminWorkspaceScreen(
              title: 'Access restricted',
              description: 'Your admin role does not have access to this area.',
            ),
          ),
        ],
      ),
      GoRoute(
        path: '/driver/orders',
        builder: (context, state) => const DriverOrdersScreen(),
      ),
      GoRoute(
        path: '/driver/request/:id',
        builder: (context, state) =>
            DriverRequestScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/driver/assigned/:id',
        builder: (context, state) =>
            DriverAssignedOrderScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/driver/access-issue/:id',
        builder: (context, state) =>
            DriverAccessIssueScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/driver/trip/:id',
        builder: (context, state) =>
            DriverTripControlsScreen(orderId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/driver/notifications',
        builder: (context, state) => const AppNotificationsScreen(),
      ),
      GoRoute(
        path: '/vendor/notifications',
        builder: (context, state) => const AppNotificationsScreen(),
      ),
      GoRoute(
        path: '/customer/bookings',
        builder: (context, state) => const CustomerBookingsScreen(),
      ),
      GoRoute(
        path: '/customer/plans',
        builder: (context, state) => const CustomerPlansScreen(),
      ),
      GoRoute(
        path: '/customer/account',
        builder: (context, state) => const CustomerAccountScreen(),
      ),
      GoRoute(
        path: '/customer/booking',
        builder: (context, state) => CustomerBookingScreen(
          initialServiceCode: state.uri.queryParameters['service'],
        ),
      ),
      GoRoute(
        path: '/customer/tracking',
        builder: (context, state) {
          final bookingId = state.uri.queryParameters['id'];
          if (bookingId == null || bookingId.isEmpty) {
            return const PlaceholderScreen(screenName: 'Delivery tracking');
          }
          return CustomerTrackingScreen(
            bookingId: bookingId,
            reference: state.uri.queryParameters['reference'],
          );
        },
      ),
      GoRoute(
        path: '/customer/payment',
        builder: (context, state) {
          final checkoutId = state.uri.queryParameters['checkoutId'];
          if (checkoutId == null || checkoutId.isEmpty) {
            return const PlaceholderScreen(screenName: 'Payment');
          }
          final amount = int.tryParse(
            state.uri.queryParameters['amount'] ?? '',
          );
          return CustomerPaymentScreen(
            checkoutId: checkoutId,
            reference: state.uri.queryParameters['reference'],
            amountPaise: amount,
          );
        },
      ),
      GoRoute(
        path: '/support',
        builder: (context, state) => const SupportScreen(),
      ),
      GoRoute(
        path: '/placeholder/:name',
        builder: (context, state) => PlaceholderScreen(
          screenName: _placeholderName(state.pathParameters['name']),
          action: state.pathParameters['name'] == 'account'
              ? const _SignOutAction()
              : null,
        ),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refreshListenable.dispose();
  });
  return router;
});

class _AuthRouterRefresh extends ChangeNotifier {
  _AuthRouterRefresh(Ref ref) {
    ref.listen(authControllerProvider, (previous, next) => notifyListeners());
  }
}

class _SignOutAction extends ConsumerWidget {
  const _SignOutAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TextButton(
      onPressed: () async {
        await ref.read(authControllerProvider.notifier).signOut();
        if (context.mounted) context.go('/auth/customer');
      },
      child: const Text('Sign out'),
    );
  }
}

String _placeholderName(String? routeName) {
  final name = routeName ?? 'Feature';
  return name
      .split('-')
      .map(
        (word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}',
      )
      .join(' ');
}

class RoleHomePlaceholderScreen extends ConsumerWidget {
  const RoleHomePlaceholderScreen({required this.role, super.key});

  final UserRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PlaceholderScreen(
      screenName: '${role.label} home',
      action: TextButton(
        onPressed: () async {
          try {
            await ref.read(authControllerProvider.notifier).signOut();
            if (context.mounted) {
              context.go('/auth/customer');
            }
          } on PlatformException {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Unable to clear saved credentials.'),
                ),
              );
            }
          }
        },
        child: const Text('Sign out'),
      ),
    );
  }
}
