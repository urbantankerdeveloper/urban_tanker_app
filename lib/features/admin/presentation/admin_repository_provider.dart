import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../auth/domain/entities/auth_session.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/admin_bookings.dart';
import '../data/api_admin_repository.dart';
import '../data/api_admin_management_repository.dart';
import '../domain/admin_dashboard.dart';
import '../domain/admin_management.dart';
import '../domain/admin_repository.dart';

final adminRepositoryProvider = Provider<AdminRepository>(
  (ref) => ApiAdminRepository(ref.watch(apiClientProvider).dio),
);

final adminManagementRepositoryProvider = Provider<AdminManagementRepository>(
  (ref) => ApiAdminManagementRepository(ref.watch(apiClientProvider).dio),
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

final adminBookingsProvider = FutureProvider.autoDispose
    .family<AdminBookingPage, AdminBookingsQuery>(
      (ref, query) => ref
          .watch(adminRepositoryProvider)
          .getBookings(
            page: query.page,
            status: query.status,
            search: query.search,
          ),
    );

final adminBookingProvider = FutureProvider.autoDispose
    .family<AdminBookingDetail, String>(
      (ref, id) => ref.watch(adminRepositoryProvider).getBooking(id),
    );

final adminEligibleVehiclesProvider = FutureProvider.autoDispose
    .family<List<AdminAssignmentOption>, String>(
      (ref, id) => ref.watch(adminRepositoryProvider).getEligibleVehicles(id),
    );

final adminPartnerRowsProvider = FutureProvider.autoDispose
    .family<List<AdminRecord>, String>(
      (ref, type) =>
          ref.watch(adminManagementRepositoryProvider).getPartnerRows(type),
    );

typedef AdminPartnerDetailQuery = ({String type, String id});

final adminPartnerDetailProvider = FutureProvider.autoDispose
    .family<AdminRecord, AdminPartnerDetailQuery>(
      (ref, query) => ref
          .watch(adminManagementRepositoryProvider)
          .getPartnerDetail(query.type, query.id),
    );

final adminPartnerDocumentsProvider = FutureProvider.autoDispose
    .family<List<AdminRecord>, AdminPartnerDetailQuery>(
      (ref, query) => ref
          .watch(adminManagementRepositoryProvider)
          .getPartnerDocuments(query.type, query.id),
    );

final adminPartnerHistoryProvider = FutureProvider.autoDispose
    .family<List<AdminRecord>, String>(
      (ref, id) =>
          ref.watch(adminManagementRepositoryProvider).getPartnerHistory(id),
    );

typedef AdminPaymentsQuery = ({int page, bool attentionOnly});

final adminPaymentsProvider = FutureProvider.autoDispose
    .family<AdminRecordPage, AdminPaymentsQuery>(
      (ref, query) => ref
          .watch(adminManagementRepositoryProvider)
          .getPayments(page: query.page, attentionOnly: query.attentionOnly),
    );

final adminPayoutsProvider = FutureProvider.autoDispose
    .family<AdminRecordPage, int>(
      (ref, page) =>
          ref.watch(adminManagementRepositoryProvider).getPayouts(page: page),
    );

final adminServicesProvider = FutureProvider.autoDispose
    .family<AdminRecordPage, int>(
      (ref, page) =>
          ref.watch(adminManagementRepositoryProvider).getServices(page: page),
    );

final adminCouponsProvider = FutureProvider.autoDispose
    .family<AdminRecordPage, int>(
      (ref, page) =>
          ref.watch(adminManagementRepositoryProvider).getCoupons(page: page),
    );

final adminNotificationSettingsProvider =
    FutureProvider.autoDispose<AdminRecord>(
      (ref) => ref
          .watch(adminManagementRepositoryProvider)
          .getNotificationSettings(),
    );

final adminDispatchSettingsProvider = FutureProvider.autoDispose<AdminRecord>(
  (ref) => ref.watch(adminManagementRepositoryProvider).getDispatchSettings(),
);

typedef AdminNotificationLogQuery = ({
  int page,
  String? status,
  String? channel,
});

final adminNotificationOutboxProvider = FutureProvider.autoDispose
    .family<AdminRecordPage, AdminNotificationLogQuery>(
      (ref, query) => ref
          .watch(adminManagementRepositoryProvider)
          .getNotificationOutbox(
            page: query.page,
            status: query.status,
            channel: query.channel,
          ),
    );

final adminUsersProvider = FutureProvider.autoDispose<List<AdminRecord>>(
  (ref) => ref.watch(adminManagementRepositoryProvider).getAdminUsers(),
);

typedef AdminReportQuery = ({String type, DateTime from, DateTime to});

final adminReportProvider = FutureProvider.autoDispose
    .family<AdminRecord, AdminReportQuery>(
      (ref, query) => ref
          .watch(adminManagementRepositoryProvider)
          .getReport(type: query.type, from: query.from, to: query.to),
    );

typedef AdminAuditLogsQuery = ({int page, String? action, String? entityType});

final adminAuditLogsProvider = FutureProvider.autoDispose
    .family<AdminRecordPage, AdminAuditLogsQuery>(
      (ref, query) => ref
          .watch(adminManagementRepositoryProvider)
          .getAuditLogs(
            page: query.page,
            action: query.action,
            entityType: query.entityType,
          ),
    );
