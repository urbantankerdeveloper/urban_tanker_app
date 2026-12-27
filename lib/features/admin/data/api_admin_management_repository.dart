import 'package:dio/dio.dart';

import '../domain/admin_management.dart';
import '../domain/admin_repository.dart';

class ApiAdminManagementRepository implements AdminManagementRepository {
  const ApiAdminManagementRepository(this._dio);

  final Dio _dio;

  @override
  Future<List<AdminRecord>> getPartnerRows(String type) async {
    if (type == 'pending') {
      final pages = await Future.wait([
        for (final status in const [
          'submitted',
          'under_review',
          'additional_info_required',
        ])
          _get(
            '/admin/partner-applications',
            query: {'status': status, 'page': 1, 'pageSize': 100},
          ),
      ]);
      final rows = pages.expand(adminRecordRows).toList(growable: false);
      rows.sort(
        (left, right) =>
            _string(right['created_at']).compareTo(_string(left['created_at'])),
      );
      return rows;
    }
    final path = switch (type) {
      'vendors' => '/admin/vendors',
      'drivers' => '/admin/drivers',
      'vehicles' => '/admin/vehicles',
      _ => throw ArgumentError.value(type, 'type', 'Unknown partner type'),
    };
    return adminRecordRows(
      await _get(path, query: const {'page': 1, 'pageSize': 100}),
    );
  }

  @override
  Future<AdminRecord> getPartnerDetail(String type, String id) async {
    final collection = type == 'application'
        ? 'partner-applications'
        : 'vendors';
    return adminRecordMap(await _get('/admin/$collection/$id'));
  }

  @override
  Future<List<AdminRecord>> getPartnerDocuments(String type, String id) async {
    final collection = type == 'application'
        ? 'partner-applications'
        : 'vendors';
    return adminRecordRows(await _get('/admin/$collection/$id/documents'));
  }

  @override
  Future<List<AdminRecord>> getPartnerHistory(String id) async =>
      adminRecordRows(await _get('/admin/partner-applications/$id/history'));

  @override
  Future<void> reviewPartnerApplication(
    String id, {
    required String status,
    String? reviewNote,
  }) async {
    await _patch(
      '/admin/partner-applications/$id',
      data: {
        'status': status,
        if (reviewNote != null && reviewNote.trim().isNotEmpty)
          'reviewNote': reviewNote.trim(),
      },
    );
  }

  @override
  Future<void> updatePartnerStatus({
    required String type,
    required String id,
    required String status,
    String? reason,
  }) async {
    final normalizedType = type.endsWith('s')
        ? type.substring(0, type.length - 1)
        : type;
    if (normalizedType == 'vendor') {
      await _patch(
        '/admin/vendors/$id/status',
        data: {
          'status': status,
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } else if (normalizedType == 'driver' || normalizedType == 'vehicle') {
      await _patch(
        '/admin/${normalizedType}s/$id/status',
        data: {
          'verification': status,
          'isActive': status == 'approved',
          if (reason != null && reason.trim().isNotEmpty)
            'reason': reason.trim(),
        },
      );
    } else {
      throw ArgumentError.value(type, 'type', 'Unknown partner type');
    }
  }

  @override
  Future<void> updateDocumentStatus({
    required String id,
    required String verification,
    String? reason,
  }) async {
    await _patch(
      '/admin/documents/$id/status',
      data: {
        'verification': verification,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
  }

  @override
  Future<AdminRecordPage> getPayments({
    required int page,
    required bool attentionOnly,
  }) async => adminRecordPage(
    await _get(
      '/admin/payments',
      query: {
        'page': page,
        'pageSize': 25,
        if (attentionOnly) 'attention': '1',
      },
    ),
  );

  @override
  Future<AdminRecordPage> getPayouts({required int page}) async =>
      adminRecordPage(
        await _get('/admin/payouts', query: {'page': page, 'pageSize': 25}),
      );

  @override
  Future<void> updatePayoutStatus(String id, String status) async {
    await _patch('/admin/payouts/$id/status', data: {'status': status});
  }

  @override
  Future<List<AdminRecord>> settlePayouts({
    required DateTime from,
    required DateTime to,
  }) async {
    final result = adminRecordMap(
      await _post(
        '/admin/payouts/settle',
        data: {'from': _date(from), 'to': _date(to)},
      ),
    );
    return adminRecordRows(result['payouts']);
  }

  @override
  Future<AdminRecordPage> getServices({required int page}) async =>
      adminRecordPage(
        await _get('/admin/services', query: {'page': page, 'pageSize': 50}),
      );

  @override
  Future<void> updatePricing({
    required String serviceId,
    required int? basePricePaise,
    required Map<String, Map<String, int>>? optionSurchargesPaise,
    required DateTime? effectiveFrom,
    required DateTime? effectiveTo,
  }) async {
    await _patch(
      '/admin/services/$serviceId/pricing',
      data: {
        'basePricePaise': ?basePricePaise,
        'optionSurchargesPaise': ?optionSurchargesPaise,
        'effectiveFrom': ?_dateNullable(effectiveFrom),
        'effectiveTo': ?_dateNullable(effectiveTo),
      },
    );
  }

  @override
  Future<AdminRecordPage> getCoupons({required int page}) async =>
      adminRecordPage(
        await _get('/admin/coupons', query: {'page': page, 'pageSize': 25}),
      );

  @override
  Future<void> createCoupon({
    required String code,
    required String label,
    required String discount,
    required double? maxDiscountRupees,
    required DateTime expires,
  }) async {
    await _post(
      '/admin/coupons',
      data: {
        'code': code.trim().toUpperCase(),
        'label': label.trim(),
        'discount': discount.trim(),
        'maxDiscountRupees': ?maxDiscountRupees,
        'expires': _date(expires),
        'active': true,
      },
    );
  }

  @override
  Future<void> updateCoupon({
    required String id,
    required String? label,
    required String? discount,
    required double? maxDiscountRupees,
    required bool updateMaxDiscount,
    required DateTime? expires,
    required bool? active,
  }) async {
    await _patch(
      '/admin/coupons/$id',
      data: {
        'label': ?label?.trim(),
        'discount': ?discount?.trim(),
        if (updateMaxDiscount) 'maxDiscountRupees': maxDiscountRupees,
        'expires': ?_dateNullable(expires),
        'active': ?active,
      },
    );
  }

  @override
  Future<AdminRecord> getDispatchSettings() async =>
      adminRecordMap(await _get('/admin/dispatch-settings'));

  @override
  Future<AdminRecord> updateDispatchSettings(bool enabled) async =>
      adminRecordMap(
        await _patch(
          '/admin/dispatch-settings',
          data: {'manualAssignmentModeEnabled': enabled},
        ),
      );

  @override
  Future<AdminRecord> getNotificationSettings() async =>
      adminRecordMap(await _get('/admin/notification-settings'));

  @override
  Future<AdminRecord> updateNotificationSettings({
    required int unassignedAlertMinutes,
    required List<String> emailRecipients,
    required List<String> whatsappRecipients,
  }) async => adminRecordMap(
    await _patch(
      '/admin/notification-settings',
      data: {
        'unassignedAlertMinutes': unassignedAlertMinutes,
        'emailRecipients': emailRecipients,
        'whatsappRecipients': whatsappRecipients,
      },
    ),
  );

  @override
  Future<AdminRecordPage> getNotificationOutbox({
    required int page,
    String? status,
    String? channel,
  }) async => adminRecordPage(
    await _get(
      '/admin/notification-outbox',
      query: {
        'page': page,
        'pageSize': 25,
        if (status != null && status != 'all') 'status': status,
        if (channel != null && channel != 'all') 'channel': channel,
      },
    ),
  );

  @override
  Future<void> resendNotification(String id) async {
    await _post('/admin/notification-outbox/$id/resend');
  }

  @override
  Future<List<AdminRecord>> getAdminUsers() async =>
      adminRecordRows(await _get('/admin-access/admins'));

  @override
  Future<void> reviewAdminAccessRequest(String id, String decision) async {
    await _patch('/admin-access/requests/$id', data: {'decision': decision});
  }

  @override
  Future<void> updateAdminUserRole(String id, String adminRole) async {
    await _patch(
      '/admin-access/admins/$id/role',
      data: {'adminRole': adminRole},
    );
  }

  @override
  Future<void> updateAdminUserStatus(String id, bool active) async {
    await _patch('/admin-access/admins/$id/status', data: {'isActive': active});
  }

  @override
  Future<AdminRecord> getReport({
    required String type,
    required DateTime from,
    required DateTime to,
  }) async => adminRecordMap(
    await _post(
      '/admin/reports',
      data: {'type': type, 'from': _date(from), 'to': _date(to)},
    ),
  );

  @override
  Future<AdminRecordPage> getAuditLogs({
    required int page,
    String? action,
    String? entityType,
  }) async => adminRecordPage(
    await _get(
      '/admin/audit-logs',
      query: {
        'page': page,
        'pageSize': 25,
        if (action != null && action.isNotEmpty) 'action': action,
        if (entityType != null && entityType.isNotEmpty)
          'entityType': entityType,
      },
    ),
  );

  Future<Object?> _get(String path, {Map<String, Object>? query}) async {
    try {
      return (await _dio.get<Object?>(path, queryParameters: query)).data;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Future<Object?> _patch(String path, {required Object data}) async {
    try {
      return (await _dio.patch<Object?>(path, data: data)).data;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  Future<Object?> _post(String path, {Object? data}) async {
    try {
      return (await _dio.post<Object?>(path, data: data)).data;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  AdminRequestFailure _failure(DioException error) {
    final statusCode = error.response?.statusCode;
    final body = error.response?.data;
    final serverMessage = body is Map && body['error'] is String
        ? body['error']! as String
        : null;
    final offline = {
      DioExceptionType.connectionError,
      DioExceptionType.connectionTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.sendTimeout,
    }.contains(error.type);
    return AdminRequestFailure(
      message:
          serverMessage ??
          (offline
              ? 'You appear to be offline. Check your connection and retry.'
              : 'The admin request could not be completed. Try again.'),
      permissionDenied: statusCode == 403,
      offline: offline,
    );
  }
}

String _string(Object? value) => value is String ? value : '';

String _date(DateTime value) => value.toIso8601String().substring(0, 10);

String? _dateNullable(DateTime? value) => value == null ? null : _date(value);
