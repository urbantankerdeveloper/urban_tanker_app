import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/auth/data/mock_auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_result.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';

void main() {
  const repository = MockAuthRepository();

  test('authenticates the vendor test account without OTP', () async {
    final session = await repository.signInWithPassword(
      identifier: 'vendor@urbantanker.in',
      password: 'VendorTestOnly123!',
    );

    expect(session, isA<Authenticated>());
    final authenticated = (session as Authenticated).session;
    expect(authenticated.role, UserRole.vendor);
    expect(authenticated.method, AuthMethod.password);
    expect(authenticated.email, 'vendor@urbantanker.in');
  });

  test('authenticates the driver partner test account without OTP', () async {
    final session = await repository.signInWithPassword(
      identifier: 'partner@urbantanker.in',
      password: 'DriverTestOnly123!',
    );

    expect(session, isA<Authenticated>());
    final authenticated = (session as Authenticated).session;
    expect(authenticated.role, UserRole.deliveryPartner);
    expect(authenticated.email, 'partner@urbantanker.in');
  });

  test('requires email MFA for test admin credentials', () async {
    final result = await repository.signInWithPassword(
      identifier: 'admin@urbantanker.in',
      password: 'AdminTestOnly123!',
    );

    expect(result, isA<AdminMfaRequired>());
    final challenge = (result as AdminMfaRequired).challenge;
    final session = await repository.verifyAdminMfa(
      challenge: challenge,
      code: '000000',
    );
    expect(session.role, UserRole.admin);
    expect(session.adminRole, AdminRole.superAdmin);
  });

  test('rejects invalid passwords', () async {
    await expectLater(
      repository.signInWithPassword(
        identifier: 'vendor@urbantanker.in',
        password: 'wrong',
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('does not accept arbitrary accounts by default', () async {
    await expectLater(
      repository.signInWithPassword(
        identifier: 'other@example.com',
        password: 'password',
      ),
      throwsA(isA<AuthException>()),
    );
  });
}
