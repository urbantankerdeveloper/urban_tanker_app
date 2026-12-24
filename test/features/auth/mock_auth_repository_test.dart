import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/auth/data/mock_auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';

void main() {
  const repository = MockAuthRepository();

  test('authenticates the vendor test account without OTP', () async {
    final session = await repository.signInWithPassword(
      identifier: 'vendor@urbantanker.in',
      password: 'VendorTestOnly123!',
      role: UserRole.vendor,
    );

    expect(session.role, UserRole.vendor);
    expect(session.method, AuthMethod.password);
    expect(session.email, 'vendor@urbantanker.in');
  });

  test('authenticates the driver partner test account without OTP', () async {
    final session = await repository.signInWithPassword(
      identifier: 'partner@urbantanker.in',
      password: 'DriverTestOnly123!',
      role: UserRole.deliveryPartner,
    );

    expect(session.role, UserRole.deliveryPartner);
    expect(session.email, 'partner@urbantanker.in');
  });

  test('rejects invalid passwords and role mismatches', () async {
    await expectLater(
      repository.signInWithPassword(
        identifier: 'vendor@urbantanker.in',
        password: 'wrong',
        role: UserRole.vendor,
      ),
      throwsA(isA<AuthException>()),
    );
    await expectLater(
      repository.signInWithPassword(
        identifier: 'vendor@urbantanker.in',
        password: 'VendorTestOnly123!',
        role: UserRole.deliveryPartner,
      ),
      throwsA(isA<AuthException>()),
    );
  });

  test('does not accept arbitrary accounts by default', () async {
    await expectLater(
      repository.signInWithPassword(
        identifier: 'other@example.com',
        password: 'password',
        role: UserRole.vendor,
      ),
      throwsA(isA<AuthException>()),
    );
  });
}
