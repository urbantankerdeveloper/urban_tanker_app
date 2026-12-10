import '../domain/entities/auth_challenge.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_session.dart';

class MockAuthRepository implements AuthRepository {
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
    return AuthSession(role: role, method: AuthMethod.password);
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
