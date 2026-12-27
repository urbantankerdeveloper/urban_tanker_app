import 'package:dio/dio.dart';

import '../../../core/storage/session_token_store.dart';
import '../domain/auth_repository.dart';
import '../domain/entities/admin_mfa_challenge.dart';
import '../domain/entities/auth_challenge.dart';
import '../domain/entities/auth_result.dart';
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
      if (error.response?.statusCode == 401 ||
          error.response?.statusCode == 403) {
        await tokens.clear();
        return null;
      }
      rethrow;
    }
  }

  @override
  Future<AuthResult> signInWithPassword({
    required String identifier,
    required String password,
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
      return await _authResultFromPayload(payload, AuthMethod.password);
    } on DioException catch (error) {
      throw AuthException(_serverMessage(error));
    }
  }

  @override
  Future<AuthChallenge> requestOtp({required String phoneNumber}) async {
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
      return AuthChallenge(challengeId: challengeId, phoneNumber: phoneNumber);
    } on DioException catch (error) {
      throw AuthException(_serverMessage(error));
    }
  }

  @override
  Future<AuthResult> verifyOtp({
    required String challengeId,
    required String phoneNumber,
    required String code,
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
      return await _authResultFromPayload(payload, AuthMethod.mobileOtp);
    } on DioException catch (error) {
      throw AuthException(_serverMessage(error));
    }
  }

  @override
  Future<AuthSession> verifyAdminMfa({
    required AdminMfaChallenge challenge,
    required String code,
  }) async {
    try {
      final response = await dio.post<Object?>(
        '/auth/email/admin-mfa/verify-otp',
        data: {'challengeId': challenge.challengeId, 'otp': code},
      );
      final payload = _map(response.data);
      final session = _sessionFromUser(
        _map(payload['user']),
        method: challenge.firstFactorMethod,
      );
      if (session.role != UserRole.admin || session.adminRole == null) {
        throw const AuthException(
          'The server returned an invalid admin session.',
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
    final role = _roleFromBackend(user['role']);
    final adminRole = role == UserRole.admin
        ? adminRoleFromBackend(user['adminRole'])
        : null;
    if (role == UserRole.admin && adminRole == null) {
      throw const AuthException('This admin account has no valid access role.');
    }
    return AuthSession(
      role: role,
      method: method,
      adminRole: adminRole,
      userId: user['id'] is String ? user['id']! as String : null,
      name: user['name'] is String ? user['name']! as String : null,
      email: user['email'] is String ? user['email']! as String : null,
    );
  }

  Future<AuthResult> _authResultFromPayload(
    Map<String, Object?> payload,
    AuthMethod method,
  ) async {
    if (payload['mfaRequired'] == true) {
      final challengeId = payload['challengeId'];
      final emailHint = payload['emailHint'];
      final expiresInSeconds = payload['expiresInSeconds'];
      if (challengeId is! String ||
          challengeId.isEmpty ||
          emailHint is! String ||
          expiresInSeconds is! int) {
        throw const AuthException(
          'The server returned an invalid MFA challenge.',
        );
      }
      return AdminMfaRequired(
        AdminMfaChallenge(
          challengeId: challengeId,
          emailHint: emailHint,
          firstFactorMethod: method,
          expiresInSeconds: expiresInSeconds,
        ),
      );
    }
    final session = _sessionFromUser(_map(payload['user']), method: method);
    await _saveTokens(payload);
    return Authenticated(session);
  }

  UserRole _roleFromBackend(Object? value) {
    return switch (value) {
      'customer' => UserRole.customer,
      'vendor' => UserRole.vendor,
      'driver' || 'delivery_partner' => UserRole.deliveryPartner,
      'admin' => UserRole.admin,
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
