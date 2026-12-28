import '../domain/entities/auth_challenge.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/admin_mfa_challenge.dart';
import '../domain/entities/auth_result.dart';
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
    _MockAccount(
      email: 'admin@urbantanker.in',
      password: 'AdminTestOnly123!',
      name: 'Test Admin',
      role: UserRole.admin,
    ),
  ];

  @override
  Future<AuthSession?> restoreSession() async => null;

  @override
  Future<AuthResult> signInWithPassword({
    required String identifier,
    required String password,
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
      return Authenticated(
        AuthSession(role: UserRole.customer, method: AuthMethod.password),
      );
    }
    if (account.password != password) {
      throw const AuthException('The test account password is incorrect.');
    }
    if (account.role == UserRole.admin) {
      return AdminMfaRequired(
        AdminMfaChallenge(
          challengeId: '00000000-0000-4000-8000-000000000002',
          emailHint: 'a***@urbantanker.in',
          firstFactorMethod: AuthMethod.password,
          expiresInSeconds: 600,
        ),
      );
    }
    return Authenticated(
      AuthSession(
        role: account.role,
        method: AuthMethod.password,
        userId: 'test-only-${account.role.routeSegment}',
        name: account.name,
        email: account.email,
      ),
    );
  }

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
  }) async {
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(phone) ||
        !RegExp(r'^\d{6}$').hasMatch(phoneOtp) ||
        phoneChallengeId != '00000000-0000-4000-8000-000000000001' ||
        password.length < 8) {
      throw const AuthException(
        'Verify your mobile number, then enter a valid password.',
      );
    }
    if (emailChallengeId.isEmpty && emailOtp.isEmpty) {
      return const SignupResult(emailVerificationRequired: true);
    }
    if (!RegExp(r'^\d{6}$').hasMatch(emailOtp) ||
        emailChallengeId != '00000000-0000-4000-8000-000000000003') {
      throw const AuthException('Enter the 6-digit email verification code.');
    }
    return SignupResult(
      session: AuthSession(
        role: role,
        roles: [role],
        method: AuthMethod.password,
        name: name,
        email: email,
      ),
    );
  }

  @override
  Future<String> requestSignupEmailOtp({required String email}) async {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      throw const AuthException('Enter a valid email address.');
    }
    return '00000000-0000-4000-8000-000000000003';
  }

  @override
  Future<EmailVerificationResult> verifySignupEmail({
    required String email,
    required String challengeId,
    required String code,
  }) async {
    if (challengeId != '00000000-0000-4000-8000-000000000003' ||
        !RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const AuthException('Enter the 6-digit email verification code.');
    }
    return EmailVerificationResult(
      session: AuthSession(
        role: UserRole.customer,
        method: AuthMethod.password,
        email: email,
      ),
    );
  }

  @override
  Future<AuthSession> addRole(UserRole role) async => AuthSession(
    role: role,
    roles: UserRole.values,
    method: AuthMethod.password,
  );

  @override
  Future<AuthSession> selectRole(UserRole role) async => AuthSession(
    role: role,
    roles: UserRole.values,
    method: AuthMethod.password,
  );

  @override
  Future<AuthChallenge> requestOtp({required String phoneNumber}) async {
    if (!RegExp(r'^\d{10}$').hasMatch(phoneNumber)) {
      throw const AuthException('Enter a valid 10-digit mobile number.');
    }
    return AuthChallenge(
      challengeId: '00000000-0000-4000-8000-000000000001',
      phoneNumber: phoneNumber,
    );
  }

  @override
  Future<AuthResult> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    String? name,
  }) async {
    if (!RegExp(r'^\d{10}$').hasMatch(phoneNumber)) {
      throw const AuthException('Enter a valid 10-digit mobile number.');
    }
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      throw const AuthException('Enter the 6-digit code.');
    }
    return Authenticated(
      AuthSession(role: UserRole.customer, method: AuthMethod.mobileOtp),
    );
  }

  @override
  Future<AuthSession> verifyAdminMfa({
    required AdminMfaChallenge challenge,
    required String code,
  }) async {
    if (challenge.challengeId != '00000000-0000-4000-8000-000000000002' ||
        code != '000000') {
      throw const AuthException('The test admin verification code is invalid.');
    }
    return AuthSession(
      role: UserRole.admin,
      adminRole: AdminRole.superAdmin,
      method: challenge.firstFactorMethod,
      userId: 'test-only-admin',
      name: 'Test Admin',
      email: 'admin@urbantanker.in',
    );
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
