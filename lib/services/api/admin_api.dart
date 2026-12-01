import '../../models/account.dart';
import '../../models/admin_dashboard_summary.dart';
import '../../models/admin_enquiry_page.dart';
import '../../models/dispatcher.dart';
import '../../models/vendor.dart';
import 'api_decode.dart';
import 'api_transport.dart';
import 'api_types.dart';

/// Admin and dispatcher endpoints: vendors, customers, orders, alerts, fleet,
/// services, promos, payouts, reports and audit logs.
class AdminApi {
  AdminApi(this._api);

  final ApiTransport _api;

  Future<bool> adminApprovalRequiredEnabled() async {
    final response = await _api.request('GET', '/config/flags');
    final decoded = decodeBody(response);
    if (decoded is! Map<String, dynamic> ||
        decoded['admin_approval_required_enabled'] is! bool) {
      throw const FormatException('The feature flags response was invalid.');
    }
    return decoded['admin_approval_required_enabled'] as bool;
  }

  Future<Map<String, bool>> adminRoleFeatureFlags() async {
    final response = await _api.request('GET', '/config/flags');
    final decoded = decodeBody(response);
    const names = ['adminRoleSwitcher', 'adminRoleManagement'];
    if (decoded is! Map<String, dynamic> ||
        names.any((name) => decoded[name] is! bool)) {
      throw const FormatException('The feature flags response was invalid.');
    }
    return {for (final name in names) name: decoded[name] as bool};
  }

  Future<Map<String, dynamic>> roleFeatureReauth({
    required String purpose,
    required String method,
    required String credential,
  }) async {
    final response = await _api.request(
      'POST',
      '/admin/role-feature-reauth',
      body: {'purpose': purpose, 'method': method, 'credential': credential},
      retry: false,
    );
    return mapResponse(response, 'role feature re-authentication');
  }

  Future<Map<String, dynamic>> roleSwitchStart({
    required String targetRole,
    required String reauthProof,
  }) async {
    final response = await _api.request(
      'POST',
      '/admin/role-switch/start',
      body: {'targetRole': targetRole, 'reauthProof': reauthProof},
      retry: false,
    );
    return mapResponse(response, 'role switch');
  }

  Future<Map<String, dynamic>> roleSwitchStop() async {
    final response = await _api.request(
      'POST',
      '/admin/role-switch/stop',
      body: const {},
      retry: false,
    );
    return mapResponse(response, 'role switch stop');
  }

  Future<Map<String, dynamic>> roleSwitchStatus() async {
    final response = await _api.request(
      'GET',
      '/admin/role-switch/status',
      retry: false,
    );
    return mapResponse(response, 'role switch status');
  }

  Future<Map<String, dynamic>> roleFeatureUsers({
    String search = '',
    String? role,
    String? status,
    int page = 1,
  }) async {
    final params = <String, String>{'page': '$page', 'pageSize': '25'};
    if (search.isNotEmpty) params['search'] = search;
    if (role != null) params['role'] = role;
    if (status != null) params['status'] = status;
    final response = await _api.request(
      'GET',
      '/admin/users?${Uri(queryParameters: params).query}',
      retry: false,
    );
    return mapResponse(response, 'role-managed users');
  }

  Future<Map<String, dynamic>> roleChangePreview({
    required String id,
    required String newRole,
  }) async {
    final response = await _api.request(
      'GET',
      '/admin/users/${Uri.encodeComponent(id)}/role-change/preview?newRole=${Uri.encodeComponent(newRole)}',
      retry: false,
    );
    return mapResponse(response, 'role change preview');
  }

  Future<Map<String, dynamic>> changeUserRole({
    required String id,
    required String newRole,
    required String reason,
    required String reauthProof,
    required int expectedVersion,
    String identityConfirmation = '',
  }) async {
    final response = await _api.request(
      'POST',
      '/admin/users/${Uri.encodeComponent(id)}/role-change',
      body: {
        'newRole': newRole,
        'reason': reason,
        'reauthProof': reauthProof,
        'confirm': true,
        'expectedVersion': expectedVersion,
        'identityConfirmation': identityConfirmation,
      },
      retry: false,
    );
    return mapResponse(response, 'role change');
  }

  Future<Map<String, dynamic>> roleChanges({int page = 1}) async {
    final response = await _api.request(
      'GET',
      '/admin/role-changes?page=$page&pageSize=50',
      retry: false,
    );
    return mapResponse(response, 'role change history');
  }

  Future<Map<String, dynamic>> undoRoleChange({
    required String changeId,
    required String reauthProof,
    required int expectedVersion,
    String identityConfirmation = '',
  }) async {
    final response = await _api.request(
      'POST',
      '/admin/role-changes/${Uri.encodeComponent(changeId)}/undo',
      body: {
        'reauthProof': reauthProof,
        'confirm': true,
        'expectedVersion': expectedVersion,
        'identityConfirmation': identityConfirmation,
      },
      retry: false,
    );
    return mapResponse(response, 'undo role change');
  }

  Future<List<Map<String, dynamic>>> adminUsers() async {
    final response = await _api.request('GET', '/admin-access/admins');
    final decoded = decodeBody(response);
    if (decoded is! List) {
      throw const FormatException('The admin users response was invalid.');
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(Map<String, dynamic>.from)
        .toList();
  }

  Future<void> setAdminUserActive(String id, {required bool isActive}) async {
    await _api.request(
      'PATCH',
      '/admin-access/admins/${Uri.encodeComponent(id)}/status',
      body: {'isActive': isActive},
      retry: false,
    );
  }

  Future<void> approveRejectedAdminUser(String id) async {
    await _api.request(
      'PATCH',
      '/admin-access/admins/${Uri.encodeComponent(id)}/approval',
      retry: false,
    );
  }

  Future<void> deleteAdminUser(String id, {required String kind}) async {
    await _api.request(
      'DELETE',
      '/admin-access/admins/${Uri.encodeComponent(id)}',
      body: {'kind': kind},
      retry: false,
    );
  }

  Future<void> reactivateAdminAccessRequest(String id) async {
    await _api.request(
      'PATCH',
      '/admin-access/requests/${Uri.encodeComponent(id)}',
      body: {'decision': 'pending'},
      retry: false,
    );
  }

  Future<void> reviewAdminAccessRequest(
    String id, {
    required String decision,
  }) async {
    await _api.request(
      'PATCH',
      '/admin-access/requests/${Uri.encodeComponent(id)}',
      body: {'decision': decision},
      retry: false,
    );
  }

  Future<List<AccountRecord>> adminVendors() =>
      _records('/admin/vendors', 'admin vendors');

  Future<List<AccountRecord>> adminCustomers() =>
      _records('/admin/customers', 'admin customers');

  Future<List<AccountRecord>> adminCoupons() =>
      _records('/admin/coupons', 'admin coupons');

  Future<List<AdminFleetVehicle>> adminVehicles() async {
    final response = await _api.request('GET', '/admin/vehicles');
    return parseList(response, AdminFleetVehicle.fromJson, 'admin vehicles');
  }

  Future<List<AdminFleetDriver>> adminDrivers() async {
    final response = await _api.request('GET', '/admin/drivers');
    return parseList(response, AdminFleetDriver.fromJson, 'admin drivers');
  }

  Future<AdminFleetVehicle> createAdminVehicle({
    required String vendorId,
    required String registrationNumber,
    required int capacityLitres,
    List<String> supportedServices = const [],
  }) async {
    final response = await _api.request(
      'POST',
      '/admin/vehicles',
      body: {
        'vendorId': vendorId,
        'registrationNumber': registrationNumber,
        'capacityLitres': capacityLitres,
        'supportedServices': supportedServices,
      },
    );
    final decoded = decodeBody(response);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The vehicle response was invalid.');
    }
    return AdminFleetVehicle.fromJson(decoded);
  }

  Future<AdminFleetDriver> createAdminDriver({
    required String vendorId,
    required String name,
    required String mobile,
    required String licenceNumber,
    double? latitude,
    double? longitude,
  }) async {
    final response = await _api.request(
      'POST',
      '/admin/drivers',
      body: {
        'vendorId': vendorId,
        'name': name,
        'mobileE164': normalizeIndianPhone(mobile),
        'licenceNumber': licenceNumber,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      },
    );
    final decoded = decodeBody(response);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The driver response was invalid.');
    }
    return AdminFleetDriver.fromJson(decoded);
  }

  Future<void> updateAdminVehicleStatus(
    String id, {
    required String verification,
    required bool isActive,
  }) async {
    await _api.request(
      'PATCH',
      '/admin/vehicles/$id/status',
      body: {'verification': verification, 'isActive': isActive},
    );
  }

  Future<void> updateAdminDriverStatus(
    String id, {
    required String verification,
    required bool isActive,
  }) async {
    await _api.request(
      'PATCH',
      '/admin/drivers/$id/status',
      body: {'verification': verification, 'isActive': isActive},
    );
  }

  Future<Map<String, dynamic>> adminHealth() async {
    final response = await _api.request('GET', '/admin/system/health');
    return mapResponse(response, 'admin health');
  }

  Future<AdminDashboardSummary> adminDashboardSummary() async {
    final response = await _api.request('GET', '/admin/dashboard-summary');
    final decoded = await decodeBodyAsync(response);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('The admin dashboard response was invalid.');
    }
    return AdminDashboardSummary.fromJson(decoded);
  }

  Future<void> updateVendorVerification(String id, String status) async {
    await _api.request(
      'PATCH',
      '/admin/vendors/$id/status',
      body: {'status': status},
    );
  }

  Future<Map<String, dynamic>> adminOrders({
    int page = 1,
    String? status,
    String? service,
    String? vendorId,
    String? from,
    String? to,
    bool? assigned,
    int pageSize = 25,
  }) async {
    final response = await _api.request(
      'GET',
      _adminPath('/orders', {
        'page': '$page',
        'pageSize': '$pageSize',
        if (status != null && status.isNotEmpty) 'status': status,
        if (service != null && service.isNotEmpty) 'service': service,
        if (vendorId != null && vendorId.isNotEmpty) 'vendorId': vendorId,
        if (from != null && from.isNotEmpty) 'from': from,
        if (to != null && to.isNotEmpty) 'to': to,
        if (assigned != null) 'assigned': '$assigned',
      }),
    );
    return mapResponse(response, 'admin orders');
  }

  Future<List<DispatcherOrder>> dispatcherOrderRows({
    int page = 1,
    String? status,
    String? service,
    String? vendorId,
    String? from,
    String? to,
    bool? assigned,
  }) async {
    final pageData = await adminOrders(
      page: page,
      status: status,
      service: service,
      vendorId: vendorId,
      from: from,
      to: to,
      assigned: assigned,
    );
    return (pageData['rows'] as List?)
            ?.whereType<Map>()
            .map(
              (row) => DispatcherOrder.fromJson(Map<String, dynamic>.from(row)),
            )
            .toList() ??
        const [];
  }

  Future<List<AccountRecord>> adminAlerts({String? status}) => _records(
    _adminPath('/alerts', {if (status != null) 'status': status}),
    'admin alerts',
  );

  Future<AccountRecord> updateDispatcherAlert(String id, String status) async {
    final response = await _api.request(
      'PATCH',
      '/admin/alerts/$id',
      body: {'status': status},
    );
    return AccountRecord(await mapResponse(response, 'dispatcher alert'));
  }

  Future<List<DispatcherAlert>> dispatcherAlertRows() async {
    final items = await adminAlerts();
    return items.map((item) => DispatcherAlert.fromJson(item.data)).toList();
  }

  Future<List<AccountRecord>> dispatcherVendors() => adminVendors();

  Future<AccountRecord> dispatcherAssignOrder(
    String orderId, {
    String? vendorId,
    String? vehicleId,
    String? driverId,
  }) => assignAdminOrder(
    orderId,
    vendorId: vendorId,
    vehicleId: vehicleId,
    driverId: driverId,
  );

  Future<Map<String, dynamic>> dispatcherDriverContact(String orderId) async {
    final response = await _api.request(
      'GET',
      '/admin/orders/$orderId/driver-contact',
    );
    return mapResponse(response, 'dispatcher driver contact');
  }

  Future<bool> dispatcherNotifyCustomer({
    required String orderId,
    required String message,
  }) async {
    final response = await _api.request(
      'POST',
      '/admin/orders/$orderId/notify-customer',
      body: {'message': message},
      retry: false,
    );
    final decoded = await mapResponse(response, 'dispatcher notification');
    if (decoded['notified'] is! bool) {
      throw const FormatException(
        'The dispatcher notification response was invalid.',
      );
    }
    return decoded['notified'] as bool;
  }

  Future<AccountRecord> dispatcherUpdateStatus(String orderId, String status) =>
      updateAdminOrderStatus(orderId, status);

  Future<AccountRecord> dispatcherCancelOrder(String orderId, String reason) =>
      cancelAdminOrder(orderId, reason);

  Future<AccountRecord> assignAdminOrder(
    String id, {
    String? vendorId,
    String? vehicleId,
    String? driverId,
  }) async {
    final response = await _api.request(
      'PATCH',
      '/admin/orders/$id/assignment',
      body: {
        if (vendorId != null) 'vendorId': vendorId,
        if (vehicleId != null) 'vehicleId': vehicleId,
        if (driverId != null) 'driverId': driverId,
      },
    );
    return AccountRecord(await mapResponse(response, 'admin assignment'));
  }

  Future<AccountRecord> updateAdminOrderStatus(String id, String status) async {
    final response = await _api.request(
      'PATCH',
      '/admin/orders/$id/status',
      body: {'status': status},
    );
    return AccountRecord(await mapResponse(response, 'admin order status'));
  }

  Future<List<Map<String, dynamic>>> adminMultiServiceOrders() async {
    final response = await _api.request('GET', '/admin/multi-service-orders');
    return mapList(response, 'multi-service orders');
  }

  Future<void> reassignMultiServiceFulfilment({
    required String fulfilmentId,
    required String vendorId,
    required String reason,
  }) async {
    final normalizedReason = reason.trim();
    if (normalizedReason.length < 5 || normalizedReason.length > 500) {
      throw const FormatException(
        'Enter an audit reason between 5 and 500 characters.',
      );
    }
    await _api.request(
      'POST',
      '/admin/multi-service-fulfilments/$fulfilmentId/reassign',
      body: {'vendorId': vendorId, 'reason': normalizedReason},
    );
  }

  Future<void> completeMultiServiceFulfilment({
    required String fulfilmentId,
    required String reason,
  }) async {
    final normalizedReason = reason.trim();
    if (normalizedReason.length < 5 || normalizedReason.length > 500) {
      throw const FormatException(
        'Enter an audit reason between 5 and 500 characters.',
      );
    }
    await _api.request(
      'POST',
      '/admin/multi-service-fulfilments/$fulfilmentId/complete',
      body: {'reason': normalizedReason},
    );
  }

  Future<AccountRecord> cancelAdminOrder(String id, String reason) async {
    final normalizedReason = reason.trim();
    if (normalizedReason.length < 2 || normalizedReason.length > 500) {
      throw const FormatException(
        'Enter a cancellation reason between 2 and 500 characters.',
      );
    }
    final response = await _api.request(
      'POST',
      '/admin/orders/$id/cancel',
      body: {'reason': normalizedReason},
    );
    return AccountRecord(
      await mapResponse(response, 'admin order cancellation'),
    );
  }

  Future<AccountRecord> adminVendor(String id) async =>
      AccountRecord(await _adminMap('/vendors/$id', 'admin vendor'));

  Future<AccountRecord> createAdminVendor(Map<String, dynamic> body) async {
    final response = await _api.request('POST', '/admin/vendors', body: body);
    return AccountRecord(await mapResponse(response, 'admin vendor'));
  }

  Future<AccountRecord> updateAdminVendor(
    String id,
    Map<String, dynamic> body,
  ) async {
    final response = await _api.request(
      'PATCH',
      '/admin/vendors/$id',
      body: body,
    );
    return AccountRecord(await mapResponse(response, 'admin vendor update'));
  }

  Future<void> deleteAdminVendor(String id) async {
    await _api.request('DELETE', '/admin/vendors/$id');
  }

  Future<AccountRecord> adminCustomer(String id) async =>
      AccountRecord(await _adminMap('/customers/$id', 'admin customer'));

  Future<AccountRecord> createAdminCustomer(Map<String, dynamic> body) async {
    final response = await _api.request('POST', '/admin/customers', body: body);
    return AccountRecord(await mapResponse(response, 'admin customer'));
  }

  Future<AccountRecord> updateAdminCustomer(
    String id,
    Map<String, dynamic> body,
  ) async {
    final response = await _api.request(
      'PATCH',
      '/admin/customers/$id',
      body: body,
    );
    return AccountRecord(await mapResponse(response, 'admin customer update'));
  }

  Future<void> deleteAdminCustomer(String id) async {
    await _api.request('DELETE', '/admin/customers/$id');
  }

  Future<AccountRecord> createAdminCoupon(Map<String, dynamic> body) async {
    final response = await _api.request('POST', '/admin/coupons', body: body);
    _api.invalidateReadCache(path: '/customer/offers');
    return AccountRecord(await mapResponse(response, 'admin coupon'));
  }

  Future<AccountRecord> updateAdminCoupon(
    String id,
    Map<String, dynamic> body,
  ) async {
    final response = await _api.request(
      'PATCH',
      '/admin/coupons/$id',
      body: body,
    );
    _api.invalidateReadCache(path: '/customer/offers');
    return AccountRecord(await mapResponse(response, 'admin coupon update'));
  }

  Future<void> deleteAdminCoupon(String id) async {
    await _api.request('DELETE', '/admin/coupons/$id');
    _api.invalidateReadCache(path: '/customer/offers');
  }

  Future<List<AccountRecord>> adminServices() async =>
      _records('/admin/services', 'admin services');

  Future<AccountRecord> createAdminService(Map<String, dynamic> body) async {
    final response = await _api.request('POST', '/admin/services', body: body);
    _invalidateServiceCatalogs();
    return AccountRecord(await mapResponse(response, 'admin service'));
  }

  Future<AccountRecord> updateAdminService(
    String id,
    Map<String, dynamic> body,
  ) async {
    final response = await _api.request(
      'PATCH',
      '/admin/services/$id',
      body: body,
    );
    _invalidateServiceCatalogs();
    return AccountRecord(await mapResponse(response, 'admin service update'));
  }

  void _invalidateServiceCatalogs() {
    _api.invalidateReadCache(path: '/customer/services');
    _api.invalidateReadCache(path: '/vendor/services');
  }

  Future<List<AccountRecord>> adminPayouts() async {
    final page = await adminPayoutPage();
    final rows = page['rows'];
    if (rows is! List) {
      throw const FormatException('The admin payouts response was invalid.');
    }
    return rows
        .whereType<Map<String, dynamic>>()
        .map(AccountRecord.new)
        .toList();
  }

  Future<List<AccountRecord>> adminPartnerApplications({String? status}) async {
    final path = _adminPath('/partner-applications', {
      if (status != null) 'status': status,
    });
    return _records(path, 'partner applications');
  }

  Future<AdminEnquiryPage> adminEnquiries({
    int page = 1,
    int pageSize = 50,
  }) async {
    if (page < 1 || pageSize < 1 || pageSize > 100) {
      throw ArgumentError('Invalid admin enquiry page.');
    }
    final response = await _api.request(
      'GET',
      _adminPath('/enquiries', {'page': '$page', 'pageSize': '$pageSize'}),
    );
    return AdminEnquiryPage.fromJson(
      await mapResponse(response, 'admin enquiries'),
    );
  }

  Future<AccountRecord> updateAdminEnquiry(
    String id, {
    required String status,
    String? responseNote,
  }) async {
    final response = await _api.request(
      'PATCH',
      '/admin/enquiries/$id',
      body: {
        'status': status,
        if (responseNote != null) 'response': responseNote,
      },
    );
    _api.invalidateReadCache(path: '/admin/enquiries');
    _api.invalidateReadCache(path: '/admin/enquiries/$id/history');
    return AccountRecord(await mapResponse(response, 'admin enquiry update'));
  }

  Future<List<AccountRecord>> adminEnquiryHistory(String id) =>
      _records('/admin/enquiries/$id/history', 'admin enquiry history');

  Future<AccountRecord> reviewPartnerApplication(
    String id, {
    required String status,
    String? reviewNote,
  }) async {
    final response = await _api.request(
      'PATCH',
      '/admin/partner-applications/$id',
      body: {
        'status': status,
        if (reviewNote != null) 'reviewNote': reviewNote,
      },
    );
    return AccountRecord(await mapResponse(response, 'partner review'));
  }

  Future<List<AccountRecord>> partnerApplicationHistory(String id) => _records(
    '/admin/partner-applications/$id/history',
    'partner application history',
  );

  Future<List<AccountRecord>> partnerApplicationDocuments(String id) =>
      _records(
        '/admin/partner-applications/$id/documents',
        'partner application documents',
      );

  Future<Map<String, dynamic>> adminReport(Map<String, dynamic> body) async {
    final response = await _api.request('POST', '/admin/reports', body: body);
    return mapResponse(response, 'admin report');
  }

  Future<void> adminStorageCleanup() async {
    await _api.request('POST', '/admin/storage/cleanup');
  }

  Future<void> sendAdminNotification(Map<String, dynamic> body) async {
    await _api.request('POST', '/admin/notifications', body: body);
  }

  Future<Map<String, dynamic>> adminPayoutPage({int page = 1}) async {
    final response = await _api.request(
      'GET',
      _adminPath('/payouts', {'page': '$page'}),
    );
    return mapResponse(response, 'admin payouts');
  }

  Future<AccountRecord> updateAdminPayout(String id, String status) async {
    final response = await _api.request(
      'PATCH',
      '/admin/payouts/$id/status',
      body: {'status': status},
    );
    return AccountRecord(await mapResponse(response, 'admin payout update'));
  }

  Future<Map<String, dynamic>> adminAuditLogs({
    int page = 1,
    String? actorId,
    String? action,
    String? entityType,
  }) async {
    final response = await _api.request(
      'GET',
      _adminPath('/audit-logs', {
        'page': '$page',
        if (actorId != null && actorId.isNotEmpty) 'actorId': actorId,
        if (action != null && action.isNotEmpty) 'action': action,
        if (entityType != null && entityType.isNotEmpty)
          'entityType': entityType,
      }),
    );
    return mapResponse(response, 'admin audit logs');
  }

  Future<List<AccountRecord>> _records(String path, String label) =>
      recordList(_api, path, label);

  String _adminPath(String path, Map<String, String> query) {
    final uri = Uri(
      path: '/admin$path',
      queryParameters: query.isEmpty ? null : query,
    );
    return uri.toString();
  }

  Future<Map<String, dynamic>> _adminMap(String path, String label) async {
    final response = await _api.request('GET', '/admin$path');
    return mapResponse(response, label);
  }
}
