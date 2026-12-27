import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/domain/entities/auth_session.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/admin_bookings.dart';
import '../data/api_admin_repository.dart';
import '../domain/admin_dashboard.dart';
import '../domain/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => ApiAdminRepository(ref.watch(apiClientProvider).dio),
);

final adminDashboardProvider = FutureProvider.autoDispose<AdminDashboardData>((
  ref,
) {
  final role = ref.watch(authControllerProvider).asData?.value?.adminRole;
  return ref
      .watch(adminRepositoryProvider)
      .getDashboard(
        includeAlerts:
            role == AdminRole.operations || role == AdminRole.superAdmin,
      );
});

final adminFleetProvider = FutureProvider.autoDispose<AdminFleetData>(
  (ref) => ref.watch(adminRepositoryProvider).getFleet(),
);

typedef AdminBookingsQuery = ({int page, String status, String? search});

final adminBookingsProvider =
    FutureProvider.autoDispose.family<AdminBookingPage, AdminBookingsQuery>(
      (ref, query) => ref.watch(adminRepositoryProvider).getBookings(
        page: query.page,
        status: query.status,
        search: query.search,
      ),
    );

final adminBookingProvider =
    FutureProvider.autoDispose.family<AdminBookingDetail, String>(
      (ref, id) => ref.watch(adminRepositoryProvider).getBooking(id),
    );

final adminEligibleVehiclesProvider =
    FutureProvider.autoDispose.family<List<AdminAssignmentOption>, String>(
      (ref, id) => ref.watch(adminRepositoryProvider).getEligibleVehicles(id),
    );
