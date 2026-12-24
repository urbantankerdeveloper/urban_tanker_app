import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/notifications/push_notification_service.dart';
import '../../../core/storage/session_token_store.dart';
import '../data/api_auth_repository.dart';
import '../data/mock_auth_repository.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_challenge.dart';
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

  Future<void> signInWithPassword({
    required String identifier,
    required String password,
    required UserRole role,
  }) async {
    final mockAuthEnabled = ref.read(appConfigProvider).mockAuthEnabled;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      if (mockAuthEnabled) {
        await ref.read(sessionTokenStoreProvider).clear();
      }
      return ref
          .read(authRepositoryProvider)
          .signInWithPassword(
            identifier: identifier,
            password: password,
            role: role,
          );
    });
  }

  Future<AuthChallenge> requestOtp({
    required String phoneNumber,
    required UserRole role,
  }) {
    return ref
        .read(authRepositoryProvider)
        .requestOtp(phoneNumber: phoneNumber, role: role);
  }

  Future<void> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    required UserRole role,
    String? name,
  }) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref
          .read(authRepositoryProvider)
          .verifyOtp(
            challengeId: challengeId,
            phoneNumber: phoneNumber,
            code: code,
            role: role,
            name: name,
          ),
    );
  }

  Future<void> signOut() async {
    await ref.read(pushNotificationServiceProvider).unregisterCurrentDevice();
    await ref.read(authRepositoryProvider).signOut();
    state = const AsyncData(null);
  }
}

class UnconfiguredAuthRepository implements AuthRepository {
  const UnconfiguredAuthRepository();

  @override
  Future<AuthSession?> restoreSession() async => null;

  @override
  Future<AuthSession> signInWithPassword({
    required String identifier,
    required String password,
    required UserRole role,
  }) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<AuthChallenge> requestOtp({
    required String phoneNumber,
    required UserRole role,
  }) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<AuthSession> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    required UserRole role,
    String? name,
  }) async {
    throw const AuthException('Authentication service is not configured.');
  }

  @override
  Future<void> signOut() async {}
}
