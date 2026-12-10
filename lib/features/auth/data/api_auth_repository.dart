import 'package:dio/dio.dart';

import '../../../core/storage/session_token_store.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/auth_challenge.dart';
import '../domain/entities/auth_session.dart';

class ApiAuthRepository implements AuthRepository {
  const ApiAuthRepository({required this.dio, required this.tokens});

  final Dio dio;
  final SessionTokenStore tokens;

  @override
  Future<AuthSession?> restoreSession() async {
    final accessToken = await tokens.readAccessToken();
    final refreshToken = await tokens.readRefreshToken();
    if (accessToken == null || refreshToken == null) {
      return null;
    }

    try {
      final response = await dio.get<Object?>('/auth/me');
      final user = _map(response.data)['user'];
      return _sessionFromUser(_map(user), method: AuthMethod.password);
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) {
        await tokens.clear();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<AuthSession> signInWithPassword({
    required String identifier,
    required String password,
    required UserRole role,
  }) async {
    try {
      final credential = identifier.trim();
      final response = await dio.post<Object?>(
        '/auth/login',
        data: {
          if (credential.contains('@'))
            'email': credential
          else
            'username': credential,
          'password': password,
        },
      );
      final payload = _map(response.data);
      final session = _sessionFromUser(
        _map(payload['user']),
        method: AuthMethod.password,
      );
      if (session.role != role) {
        throw AuthException(
          'This account is registered as ${session.role.label.toLowerCase()}.',
        );
      }
      await _saveTokens(payload);
      return session;
    } on DioException catch (error) {
      throw AuthException(_serverMessage(error));
    }
  }

  @override
  Future<AuthChallenge> requestOtp({
    required String phoneNumber,
    required UserRole role,
  }) async {
    try {
      final response = await dio.post<Object?>(
        '/auth/phone/request-otp',
        data: {'phone': phoneNumber},
      );
      final challengeId = _map(response.data)['challengeId'];
      if (challengeId is! String || challengeId.isEmpty) {
        throw const AuthException(
          'The verification code could not be prepared. Try again.',
        );
      }
      return AuthChallenge(
        challengeId: challengeId,
        phoneNumber: phoneNumber,
        role: role,
      );
    } on DioException catch (error) {
      throw AuthException(_serverMessage(error));
    }
  }

  @override
  Future<AuthSession> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
    required UserRole role,
    String? name,
  }) async {
    try {
      final response = await dio.post<Object?>(
        '/auth/phone/verify-otp',
        data: {
          'challengeId': challengeId,
          'phone': phoneNumber,
          'otp': code,
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
        },
      );
      final payload = _map(response.data);
      final session = _sessionFromUser(
        _map(payload['user']),
        method: AuthMethod.mobileOtp,
      );
      if (session.role != role) {
        throw AuthException(
          'This mobile number is registered as ${session.role.label.toLowerCase()}.',
        );
      }
      await _saveTokens(payload);
      return session;
    } on DioException catch (error) {
      throw AuthException(_serverMessage(error));
    }
  }

  @override
  Future<void> signOut() => tokens.clear();

  Future<void> _saveTokens(Map<String, Object?> payload) async {
    final accessToken = payload['accessToken'];
    final refreshToken = payload['refreshToken'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty) {
      throw const AuthException(
        'The server did not return a complete mobile session.',
      );
    }
    await tokens.writeTokens(
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  AuthSession _sessionFromUser(
    Map<String, Object?> user, {
    required AuthMethod method,
  }) {
    return AuthSession(
      role: _roleFromBackend(user['role']),
      method: method,
      userId: user['id'] is String ? user['id']! as String : null,
      name: user['name'] is String ? user['name']! as String : null,
      email: user['email'] is String ? user['email']! as String : null,
    );
  }

  UserRole _roleFromBackend(Object? value) {
    return switch (value) {
      'customer' => UserRole.customer,
      'vendor' => UserRole.vendor,
      'driver' || 'delivery_partner' => UserRole.deliveryPartner,
      _ => throw const AuthException(
        'This account type is not available in the mobile app.',
      ),
    };
  }

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    if (value is Map) {
      return Map<String, Object?>.from(value);
    }
    throw const AuthException('The server returned an invalid response.');
  }

  String _serverMessage(DioException error) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) {
      return data['error']! as String;
    }
    return 'Unable to reach the authentication service. Try again.';
  }
}
