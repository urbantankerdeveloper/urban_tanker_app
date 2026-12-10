import 'entities/auth_challenge.dart';
import 'entities/auth_session.dart';

abstract interface class AuthRepository {
  Future<AuthSession?> restoreSession();

  Future<AuthSession> signInWithPassword({
    required String identifier,
    required String password,
    required UserRole role,
  });

  Future<AuthChallenge> requestOtp({
    required String phoneNumber,
    required UserRole role,
  });

  Future<AuthSession> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    required UserRole role,
    String? name,
  });

  Future<void> signOut();
}

final class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
