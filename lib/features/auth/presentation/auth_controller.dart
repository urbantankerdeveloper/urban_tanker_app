import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/storage/session_token_store.dart';
import '../data/api_auth_repository.dart';
import '../data/mock_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/admin_mfa_challenge.dart';
import '../domain/entities/auth_challenge.dart';
import '../domain/entities/auth_result.dart';
import '../domain/entities/auth_session.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  final config = ref.watch(appConfigProvider);
  if (config.mockAuthEnabled) {
    return MockAuthRepository();
  }
  if (config.apiBaseUrl.trim().isEmpty) {
    return const UnconfiguredAuthRepository();
  }
  return ApiAuthRepository(
    dio: ref.watch(apiClientProvider).dio,
    tokens: ref.watch(sessionTokenStoreProvider),
  );
});

final authControllerProvider =
    AsyncNotifierProvider<AuthController, AuthSession?>(AuthController.new);

class AuthController extends AsyncNotifier<AuthSession?> {
  @override
  Future<AuthSession?> build() {
    return ref.read(authRepositoryProvider).restoreSession();
  }

  Future<AuthResult> signInWithPassword({
    required String identifier,
    required String password,
    UserRole? requestedRole,
  }) async {
    final mockAuthEnabled = ref.read(appConfigProvider).mockAuthEnabled;
    state = const AsyncLoading();
    try {
      if (mockAuthEnabled) {
        await ref.read(sessionTokenStoreProvider).clear();
      }
      final repository = ref.read(authRepositoryProvider);
      var result = await repository.signInWithPassword(
        identifier: identifier,
        password: password,
      );
      if (result case Authenticated(:final session)) {
        final roleToAdd = requestedRole;
        if (roleToAdd != null) {
          final selectedSession = session.roles.contains(roleToAdd)
              ? await repository.selectRole(roleToAdd)
              : await repository.addRole(roleToAdd);
          result = Authenticated(selectedSession);
        }
      }
      state = AsyncData(result is Authenticated ? result.session : null);
      return result;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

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
    state = const AsyncLoading();
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .signUp(
            name: name,
            phone: phone,
            email: email,
            password: password,
            role: role,
            phoneChallengeId: phoneChallengeId,
            phoneOtp: phoneOtp,
            emailChallengeId: emailChallengeId,
            emailOtp: emailOtp,
          );
      state = AsyncData(result.session);
      return result;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<String> requestSignupEmailOtp({required String email}) {
    return ref.read(authRepositoryProvider).requestSignupEmailOtp(email: email);
  }

  Future<EmailVerificationResult> verifySignupEmail({
    required String email,
    required String challengeId,
    required String code,
  }) async {
    state = const AsyncLoading();
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .verifySignupEmail(
            email: email,
            challengeId: challengeId,
            code: code,
          );
      state = AsyncData(result.session);
      return result;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<AuthSession> addRole(UserRole role) async {
    state = const AsyncLoading();
    try {
      final session = await ref.read(authRepositoryProvider).addRole(role);
      state = AsyncData(session);
      return session;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<AuthSession> selectRole(UserRole role) async {
    state = const AsyncLoading();
    try {
      final session = await ref.read(authRepositoryProvider).selectRole(role);
      state = AsyncData(session);
      return session;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<AuthChallenge> requestOtp({required String phoneNumber}) {
    return ref
        .read(authRepositoryProvider)
        .requestOtp(phoneNumber: phoneNumber);
  }

  Future<AuthResult> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    String? name,
  }) async {
    state = const AsyncLoading();
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .verifyOtp(
            challengeId: challengeId,
            phoneNumber: phoneNumber,
            code: code,
            name: name,
          );
      state = AsyncData(result is Authenticated ? result.session : null);
      return result;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<AuthSession> verifyAdminMfa({
    required AdminMfaChallenge challenge,
    required String code,
  }) async {
    state = const AsyncLoading();
    try {
      final session = await ref
          .read(authRepositoryProvider)
          .verifyAdminMfa(challenge: challenge, code: code);
      state = AsyncData(session);
      return session;
    } catch (error, stackTrace) {
      state = AsyncError(error, stackTrace);
      rethrow;
    }
  }

  Future<void> signOut() async {
    await ref.read(pushNotificationServiceProvider).unregisterCurrentDevice();
    await ref.read(authRepositoryProvider).signOut();
    state = const AsyncData(null);
  }

  void updateProfile({
    required String name,
    required String email,
    required String phone,
  }) {
    final session = state.asData?.value;
    if (session == null) {
      throw StateError('Cannot update a profile without an active session.');
    }
    state = AsyncData(session.copyWith(name: name, email: email, phone: phone));
  }

  void updateProfilePhoto({required String avatarUrl}) {
    final session = state.asData?.value;
    if (session == null) {
      throw StateError('Cannot update a profile without an active session.');
    }
    state = AsyncData(session.copyWith(avatarUrl: avatarUrl));
  }
}

class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  @override
  Future<AuthSession?> restoreSession() async => null;

  @override
  Future<AuthResult> signInWithPassword({
    required String identifier,
    required String password,
  }) async {
    throw const AuthException('Authentication service is not configured.');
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
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<String> requestSignupEmailOtp({required String email}) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<EmailVerificationResult> verifySignupEmail({
    required String email,
    required String challengeId,
    required String code,
  }) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<AuthSession> addRole(UserRole role) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<AuthSession> selectRole(UserRole role) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<AuthChallenge> requestOtp({required String phoneNumber}) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<AuthResult> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    String? name,
  }) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<AuthSession> verifyAdminMfa({
    required AdminMfaChallenge challenge,
    required String code,
  }) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<void> signOut() async {}
}
