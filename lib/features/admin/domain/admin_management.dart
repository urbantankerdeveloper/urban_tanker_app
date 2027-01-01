import 'dart:typed_data';

typedef AdminRecord = Map<String, Object?>;

class AdminPartnerUploadFile {
  const AdminPartnerUploadFile({
    required this.fileName,
    required this.bytes,
    required this.contentType,
  });

  final String fileName;
  final Uint8List bytes;
  final String contentType;
}

class AdminRecordPage {
  const AdminRecordPage({
    required this.rows,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<AdminRecord> rows;
  final int page;
  final int pageSize;
  final int total;
}

Map<String, Object?> adminRecordMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  throw const FormatException('Admin record is invalid.');
}

List<AdminRecord> adminRecordRows(Object? value) {
  final rows = value is List
      ? value
      : value is Map
      ? value['rows']
      : null;
  if (rows is! List) return const [];
  return rows.map(adminRecordMap).toList(growable: false);
}

AdminRecordPage adminRecordPage(Object? value) {
  final json = adminRecordMap(value);
  final rows = json['rows'];
  if (rows is! List) {
    throw const FormatException('Admin list response is invalid.');
  }
  return AdminRecordPage(
    rows: rows.map(adminRecordMap).toList(growable: false),
    page: _intValue(json['page']),
    pageSize: _intValue(json['pageSize']),
    total: _intValue(json['total']),
  );
}

int _intValue(Object? value) => value is num ? value.toInt() : 0;

abstract interface class AdminManagementRepository {
  Future<List<AdminRecord>> getPartnerRows(String type);
  Future<AdminRecord> getPartnerDetail(String type, String id);
  Future<List<AdminRecord>> getPartnerDocuments(String type, String id);
  Future<List<AdminRecord>> getPartnerHistory(String id);
  Future<void> reviewPartnerApplication(
    String id, {
    required String status,
    String? reviewNote,
  });
  Future<void> updatePartnerStatus({
    required String type,
    required String id,
    required String status,
    String? reason,
  });
  Future<AdminRecord> createVendor({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String businessName,
    required String serviceZone,
  });
  Future<AdminRecord> createDriver({
    required String? vendorId,
    required String name,
    required String mobileE164,
    required String licenceNumber,
    required AdminPartnerUploadFile profilePhoto,
    required AdminPartnerUploadFile aadhaarCard,
    required AdminPartnerUploadFile drivingLicence,
  });
  Future<AdminRecord> createVehicle({
    required String? vendorId,
    required String registrationNumber,
    required int capacityLitres,
    required AdminPartnerUploadFile registrationCertificate,
    required AdminPartnerUploadFile insuranceCopy,
  });
  Future<void> updatePartnerVendor({
    required String type,
    required String id,
    required String? vendorId,
  });
  Future<void> updatePartnerDocuments({
    required String type,
    required String id,
    required Map<String, AdminPartnerUploadFile> documents,
  });
  Future<void> updateDocumentStatus({
    required String id,
    required String verification,
    String? reason,
  });

  Future<AdminRecordPage> getPayments({
    required int page,
    required bool attentionOnly,
  });
  Future<AdminRecordPage> getPayouts({required int page});
  Future<void> updatePayoutStatus(String id, String status);
  Future<List<AdminRecord>> settlePayouts({
    required DateTime from,
    required DateTime to,
  });

  Future<AdminRecordPage> getServices({required int page});
  Future<void> updatePricing({
    required String serviceId,
    required int? basePricePaise,
    required Map<String, Map<String, int>>? optionSurchargesPaise,
    required DateTime? effectiveFrom,
    required DateTime? effectiveTo,
  });
  Future<AdminRecordPage> getCoupons({required int page});
  Future<void> createCoupon({
    required String code,
    required String label,
    required String discount,
    required double? maxDiscountRupees,
    required DateTime expires,
  });
  Future<void> updateCoupon({
    required String id,
    required String? label,
    required String? discount,
    required double? maxDiscountRupees,
    required bool updateMaxDiscount,
    required DateTime? expires,
    required bool? active,
  });
  Future<AdminRecord> getDispatchSettings();
  Future<AdminRecord> updateDispatchSettings(bool enabled);
  Future<AdminRecord> getNotificationSettings();
  Future<AdminRecord> updateNotificationSettings({
    required int unassignedAlertMinutes,
    required List<String> emailRecipients,
    required List<String> whatsappRecipients,
  });

  Future<AdminRecordPage> getNotificationOutbox({
    required int page,
    String? status,
    String? channel,
  });
  Future<void> resendNotification(String id);
  Future<List<AdminRecord>> getAdminUsers();
  Future<void> reviewAdminAccessRequest(String id, String decision);
  Future<void> updateAdminUserRole(String id, String adminRole);
  Future<void> updateAdminUserStatus(String id, bool active);
  Future<AdminRecord> getReport({
    required String type,
    required DateTime from,
    required DateTime to,
  });
  Future<AdminRecordPage> getAuditLogs({
    required int page,
    String? action,
    String? entityType,
  });
}
