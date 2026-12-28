import 'entities/auth_challenge.dart';
import 'entities/admin_mfa_challenge.dart';
import 'entities/auth_result.dart';
import 'entities/auth_session.dart';

abstract interface class AuthRepository {
  Future<AuthSession?> restoreSession();

  Future<AuthResult> signInWithPassword({
    required String identifier,
    required String password,
  });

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
  });

  Future<String> requestSignupEmailOtp({required String email});

  Future<EmailVerificationResult> verifySignupEmail({
    required String email,
    required String challengeId,
    required String code,
  });

  Future<AuthSession> addRole(UserRole role);

  Future<AuthSession> selectRole(UserRole role);

  Future<AuthChallenge> requestOtp({required String phoneNumber});

  Future<AuthResult> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    String? name,
  });

  Future<AuthSession> verifyAdminMfa({
    required AdminMfaChallenge challenge,
    required String code,
  });

  Future<void> signOut();
}

final class SignupResult {
  const SignupResult({this.session, this.emailVerificationRequired = false});

  final AuthSession? session;
  final bool emailVerificationRequired;
}

final class EmailVerificationResult {
  const EmailVerificationResult({this.session, this.approvalPending = false});

  final AuthSession? session;
  final bool approvalPending;
}

final class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

final class AccountExistsException extends AuthException {
  const AccountExistsException()
    : super(
        'This mobile number or email already exists. Sign in to add this role.',
      );
}

final class EmailVerificationRequiredException extends AuthException {
  const EmailVerificationRequiredException()
    : super('Verify your email before signing in.');
}
