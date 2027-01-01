import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:urban_tanker_app/core/theme/app_shad_theme.dart';
import 'package:urban_tanker_app/core/storage/session_token_store.dart';
import 'package:urban_tanker_app/features/auth/domain/auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/admin_mfa_challenge.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_challenge.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_result.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';
import 'package:urban_tanker_app/features/auth/presentation/auth_controller.dart';
import 'package:urban_tanker_app/features/admin/domain/admin_management.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_partners_screen.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_partner_creation_dialog.dart';
import 'package:urban_tanker_app/features/admin/presentation/admin_repository_provider.dart';

void main() {
  testWidgets('partner document replacement requires every required file', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Map<String, AdminPartnerUploadFile>? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminPartnerUploadPickerProvider.overrideWithValue(
            _TestAdminPartnerUploadPicker(),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result =
                      await showDialog<Map<String, AdminPartnerUploadFile>>(
                        context: context,
                        builder: (context) =>
                            const AdminPartnerDocumentsUpdateDialog(
                              type: 'vehicle',
                            ),
                      );
                },
                child: const Text('Open document update'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open document update'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Upload documents'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(
      find.text('Choose each required document before saving.'),
      findsOneWidget,
    );

    await _tapUpload(tester, 'admin-partner-update-vehicle_rc');
    await _tapUpload(tester, 'admin-partner-update-vehicle_insurance');
    await tester.tap(find.text('Upload documents'));
    await tester.pumpAndSettle();
    expect(result?.keys, containsAll(['vehicle_rc', 'vehicle_insurance']));
  });

  testWidgets('admin can create a vendor from the partner plus menu', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _TestAdminManagementRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminManagementRepositoryProvider.overrideWithValue(repository),
          adminPartnerUploadPickerProvider.overrideWithValue(
            _TestAdminPartnerUploadPicker(),
          ),
          authRepositoryProvider.overrideWithValue(_TestAuthRepository()),
          sessionTokenStoreProvider.overrideWithValue(_TestSessionTokenStore()),
        ],
        child: ShadTheme(
          data: AppShadTheme.admin,
          child: MaterialApp(
            builder: (context, child) => ShadAppBuilder(child: child!),
            home: const Scaffold(body: AdminPartnersScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _openAddDialog(tester, 'vendor');

    expect(find.text('Add Vendor'), findsOneWidget);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(repository.createdVendor, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-account-name')),
      'Jordan Lee',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-account-email')),
      'jordan@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-account-password')),
      'SafePass123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-contact-phone')),
      '9876543210',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-business-name')),
      'Jordan Water',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-service-zone')),
      'North Zone',
    );
    await _verifyPhone(tester);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(repository.createdVendor, {
      'name': 'Jordan Lee',
      'email': 'jordan@example.com',
      'password': 'SafePass123',
      'phone': '9876543210',
      'businessName': 'Jordan Water',
      'serviceZone': 'North Zone',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin can create standalone assets and link them to a vendor', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repository = _TestAdminManagementRepository();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminManagementRepositoryProvider.overrideWithValue(repository),
          adminPartnerUploadPickerProvider.overrideWithValue(
            _TestAdminPartnerUploadPicker(),
          ),
          authRepositoryProvider.overrideWithValue(_TestAuthRepository()),
          sessionTokenStoreProvider.overrideWithValue(_TestSessionTokenStore()),
        ],
        child: ShadTheme(
          data: AppShadTheme.admin,
          child: MaterialApp(
            builder: (context, child) => ShadAppBuilder(child: child!),
            home: const Scaffold(body: AdminPartnersScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drivers'));
    await tester.pumpAndSettle();
    await _openAddDialog(tester, 'driver');
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-driver-name')),
      'Sam Driver',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-driver-phone')),
      '9876543210',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-driver-licence')),
      'DL123456',
    );
    await _verifyPhone(tester);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(repository.createdDriver, isNull);
    expect(
      find.text('Upload the profile photo and both driver documents.'),
      findsOneWidget,
    );
    await _tapUpload(tester, 'admin-partner-driver-profile-photo');
    await _tapUpload(tester, 'admin-partner-driver-aadhaar');
    await _tapUpload(tester, 'admin-partner-driver-driving-licence');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(repository.createdDriver, {
      'vendorId': null,
      'name': 'Sam Driver',
      'mobileE164': '9876543210',
      'licenceNumber': 'DL123456',
    });

    await tester.tap(find.text('Assign vendor'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey('admin-partner-vendor-assignment')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jordan Water · approved').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repository.assignedDriverVendorId, 'vendor-1');

    await tester.drag(find.byType(ListView).first, const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await _openAddDialog(tester, 'vehicle');
    await tester.tap(find.byKey(const ValueKey('admin-partner-vendor-create')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jordan Water · approved').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-vehicle-registration')),
      'KA01AB1234',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-partner-vehicle-capacity')),
      '5000',
    );
    await _tapUpload(tester, 'admin-partner-vehicle-rc');
    await _tapUpload(tester, 'admin-partner-vehicle-insurance');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(repository.createdVehicle, {
      'vendorId': 'vendor-1',
      'registrationNumber': 'KA01AB1234',
      'capacityLitres': 5000,
    });
    expect(tester.takeException(), isNull);
  });
}

Future<void> _tapUpload(WidgetTester tester, String key) async {
  final finder = find.byKey(ValueKey(key));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _verifyPhone(WidgetTester tester) async {
  final verify = find.widgetWithText(TextButton, 'Verify');
  await tester.ensureVisible(verify);
  await tester.tap(verify);
  await tester.pump();
  expect(find.text('Verify mobile number'), findsOneWidget);
  await tester.pumpAndSettle();
  final textFields = find.byType(TextField);
  await tester.enterText(
    textFields.at(textFields.evaluate().length - 6),
    '123456',
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Use code'));
  await tester.pumpAndSettle();
}

Future<void> _openAddDialog(WidgetTester tester, String type) async {
  await tester.drag(find.byType(ListView).first, const Offset(-600, 0));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Add partner'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add $type'));
  await tester.pumpAndSettle();
}

class _TestAuthRepository implements AuthRepository {
  @override
  Future<AuthSession?> restoreSession() async => null;

  @override
  Future<AuthResult> signInWithPassword({
    required String identifier,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<SignupResult> signUp({
    required String name,
    required String phone,
    required String email,
    required String password,
    required UserRole role,
    required String phoneChallengeId,
    required String phoneOtp,
    String emailChallengeId = '',
    String emailOtp = '',
  }) async => throw UnimplementedError();

  @override
  Future<String> requestSignupEmailOtp({required String email}) async =>
      throw UnimplementedError();

  @override
  Future<EmailVerificationResult> verifySignupEmail({
    required String email,
    required String challengeId,
    required String code,
  }) async => throw UnimplementedError();

  @override
  Future<AuthSession> addRole(UserRole role) async =>
      throw UnimplementedError();

  @override
  Future<AuthSession> selectRole(UserRole role) async =>
      throw UnimplementedError();

  @override
  Future<AuthChallenge> requestOtp({required String phoneNumber}) async =>
      AuthChallenge(challengeId: 'phone-challenge', phoneNumber: phoneNumber);

  @override
  Future<AuthResult> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    String? name,
  }) async => const Authenticated(
    AuthSession(role: UserRole.vendor, method: AuthMethod.mobileOtp),
  );

  @override
  Future<AuthSession> verifyAdminMfa({
    required AdminMfaChallenge challenge,
    required String code,
  }) async => throw UnimplementedError();

  @override
  Future<void> signOut() async {}
}

class _TestSessionTokenStore extends SessionTokenStore {
  _TestSessionTokenStore() : super(FlutterSecureStorage());

  @override
  Future<String?> readAccessToken() async => null;

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}
}

class _TestAdminManagementRepository implements AdminManagementRepository {
  AdminRecord? createdVendor;
  AdminRecord? createdDriver;
  AdminRecord? createdVehicle;
  String? assignedDriverVendorId;
  String? driverVendorId;

  @override
  Future<List<AdminRecord>> getPartnerRows(String type) async {
    if (type == 'vendors') {
      return const [
        {
          'id': 'vendor-1',
          'business_name': 'Jordan Water',
          'verification': 'approved',
        },
      ];
    }
    if (type == 'drivers' && createdDriver != null) {
      return [
        {
          'id': 'driver-1',
          'vendor_id': driverVendorId,
          'name': createdDriver!['name'],
          'mobile_masked': '••••',
          'verification': 'pending',
        },
      ];
    }
    return const [];
  }

  @override
  Future<AdminRecord> createVendor({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String businessName,
    required String serviceZone,
  }) async {
    createdVendor = {
      'name': name,
      'email': email,
      'password': password,
      'phone': phone,
      'businessName': businessName,
      'serviceZone': serviceZone,
    };
    return {'id': 'vendor-1'};
  }

  @override
  Future<AdminRecord> createDriver({
    required String? vendorId,
    required String name,
    required String mobileE164,
    required String licenceNumber,
    required AdminPartnerUploadFile profilePhoto,
    required AdminPartnerUploadFile aadhaarCard,
    required AdminPartnerUploadFile drivingLicence,
  }) async {
    driverVendorId = vendorId;
    createdDriver = {
      'vendorId': vendorId,
      'name': name,
      'mobileE164': mobileE164,
      'licenceNumber': licenceNumber,
    };
    return {'id': 'driver-1'};
  }

  @override
  Future<AdminRecord> createVehicle({
    required String? vendorId,
    required String registrationNumber,
    required int capacityLitres,
    required AdminPartnerUploadFile registrationCertificate,
    required AdminPartnerUploadFile insuranceCopy,
  }) async {
    createdVehicle = {
      'vendorId': vendorId,
      'registrationNumber': registrationNumber,
      'capacityLitres': capacityLitres,
    };
    return {'id': 'vehicle-1'};
  }

  @override
  Future<void> updatePartnerVendor({
    required String type,
    required String id,
    required String? vendorId,
  }) async {
    if (type == 'drivers' && id == 'driver-1') {
      assignedDriverVendorId = vendorId;
      driverVendorId = vendorId;
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestAdminPartnerUploadPicker implements AdminPartnerUploadPicker {
  var _nextDocument = 0;

  @override
  Future<AdminPartnerUploadFile?> pickProfilePhoto() async =>
      AdminPartnerUploadFile(
        fileName: 'profile.jpg',
        bytes: Uint8List.fromList([1]),
        contentType: 'image/jpeg',
      );

  @override
  Future<AdminPartnerUploadFile?> pickDocument() async {
    _nextDocument++;
    return AdminPartnerUploadFile(
      fileName: 'document$_nextDocument.pdf',
      bytes: Uint8List.fromList([1]),
      contentType: 'application/pdf',
    );
  }
}
