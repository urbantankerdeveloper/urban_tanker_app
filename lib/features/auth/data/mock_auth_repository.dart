import '../domain/entities/auth_challenge.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_session.dart';

class MockAuthRepository implements AuthRepository {
  const MockAuthRepository({this.allowArbitraryCredentials = false});

  final bool allowArbitraryCredentials;

  static const _testAccounts = [
    _MockAccount(
      email: 'vendor@urbantanker.in',
      password: 'VendorTestOnly123!',
      name: 'Test Vendor',
      role: UserRole.vendor,
    ),
    _MockAccount(
      email: 'partner@urbantanker.in',
      password: 'DriverTestOnly123!',
      name: 'Test Driver',
      role: UserRole.deliveryPartner,
    ),
  ];

  @override
  Future<AuthSession?> restoreSession() async => null;

  @override
  Future<AuthSession> signInWithPassword({
    required String identifier,
    required String password,
    required UserRole role,
  }) async {
    if (identifier.trim().isEmpty || password.isEmpty) {
      throw const AuthException('Enter your email or username and password.');
    }
    final email = identifier.trim().toLowerCase();
    _MockAccount? account;
    for (final candidate in _testAccounts) {
      if (candidate.email == email) {
        account = candidate;
        break;
      }
    }
    if (account == null) {
      if (!allowArbitraryCredentials) {
        throw const AuthException('No test account exists for this email.');
      }
      return AuthSession(role: role, method: AuthMethod.password);
    }
    if (account.password != password) {
      throw const AuthException('The test account password is incorrect.');
    }
    if (account.role != role) {
      throw AuthException(
        'This test account is registered as ${account.role.label.toLowerCase()}.',
      );
    }
    return AuthSession(
      role: account.role,
      method: AuthMethod.password,
      userId: 'test-only-${account.role.routeSegment}',
      name: account.name,
      email: account.email,
    );
  }

  @override
  Future<AuthChallenge> requestOtp({
    required String phoneNumber,
    required UserRole role,
  }) async {
    if (!RegExp(r'^\d{10}$').hasMatch(phoneNumber)) {
      throw const AuthException('Enter a valid 10-digit mobile number.');
    }
    return AuthChallenge(
      challengeId: '00000000-0000-4000-8000-000000000001',
      phoneNumber: phoneNumber,
      role: role,
    );
  }

  @override
  Future<AuthSession> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    required UserRole role,
    String? name,
  }) async {
    if (!RegExp(r'^\d{10}$').hasMatch(phoneNumber)) {
      throw const AuthException('Enter a valid 10-digit mobile number.');
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const AuthException('Enter the 6-digit code.');
    }
    return AuthSession(role: role, method: AuthMethod.mobileOtp);
  }

  @override
  Future<void> signOut() async {}
}

class _MockAccount {
  const _MockAccount({
    required this.email,
    required this.password,
    required this.name,
    required this.role,
  });

  final String email;
  final String password;
  final String name;
  final UserRole role;
}
