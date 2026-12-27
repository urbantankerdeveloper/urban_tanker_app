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

final class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
