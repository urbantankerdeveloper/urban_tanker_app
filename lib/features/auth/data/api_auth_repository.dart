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
          if (RegExp(r'^\d{10}$').hasMatch(credential))
            'phone': credential
          else if (credential.contains('@'))
            'email': credential
          else
            'username': credential,
          'password': password,
        },
      );
      final payload = _map(response.data);
      return await _authResultFromPayload(payload, AuthMethod.password);
    } on DioException catch (error) {
      throw _authException(error);
    }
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
    try {
      final response = await dio.post<Object?>(
        '/auth/signup',
        data: {
          'name': name.trim(),
          'phone': phone,
          'email': email.trim(),
          'password': password,
          'role': _roleToBackend(role),
          'phoneChallengeId': phoneChallengeId,
          'phoneOtp': phoneOtp,
          if (emailChallengeId.isNotEmpty && emailOtp.isNotEmpty) ...{
            'emailChallengeId': emailChallengeId,
            'emailOtp': emailOtp,
          },
        },
      );
      final payload = _map(response.data);
      if (payload['emailVerificationRequired'] == true) {
        return const SignupResult(emailVerificationRequired: true);
      }
      final session = _sessionFromUser(
        _map(payload['user']),
        method: AuthMethod.password,
        fallbackRoles: [role],
      );
      await _saveTokens(payload);
      return SignupResult(session: session);
    } on DioException catch (error) {
      throw _authException(error);
    }
  }

  @override
  Future<String> requestSignupEmailOtp({required String email}) async {
    try {
      final response = await dio.post<Object?>(
        '/auth/email/signup/request-otp',
        data: {'email': email.trim()},
      );
      final challengeId = _map(response.data)['challengeId'];
      if (challengeId is! String || challengeId.isEmpty) {
        throw const AuthException(
          'The email verification code could not be prepared. Try again.',
        );
      }
      return challengeId;
    } on DioException catch (error) {
      throw _authException(error);
    }
  }

  @override
  Future<EmailVerificationResult> verifySignupEmail({
    required String email,
    required String challengeId,
    required String code,
  }) async {
    try {
      final response = await dio.post<Object?>(
        '/auth/email/verify-otp',
        data: {'email': email.trim(), 'challengeId': challengeId, 'otp': code},
      );
      final payload = _map(response.data);
      if (payload['approvalPending'] == true) {
        return const EmailVerificationResult(approvalPending: true);
      }
      final session = _sessionFromUser(
        _map(payload['user']),
        method: AuthMethod.password,
      );
      await _saveTokens(payload);
      return EmailVerificationResult(session: session);
    } on DioException catch (error) {
      throw _authException(error);
    }
  }

  @override
  Future<AuthSession> addRole(UserRole role) async {
    try {
      final response = await dio.post<Object?>(
        '/auth/roles',
        data: {'role': _roleToBackend(role)},
      );
      final roles = _rolesFromBackend(_map(response.data)['roles']);
      if (!roles.contains(role)) {
        throw const AuthException('The requested account type was not added.');
      }
      return await selectRole(role);
    } on DioException catch (error) {
      throw _authException(error);
    }
  }

  @override
  Future<AuthSession> selectRole(UserRole role) async {
    try {
      final response = await dio.post<Object?>(
        '/auth/select-role',
        data: {'role': _roleToBackend(role)},
      );
      return _sessionFromUser(
        _map(_map(response.data)['user']),
        method: AuthMethod.password,
      );
    } on DioException catch (error) {
      throw _authException(error);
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
      if (session.role != UserRole.admin) {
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
    List<UserRole> fallbackRoles = const [],
  }) {
    final role = _roleFromBackend(user['role']);
    final adminRole = role == UserRole.admin
        ? adminRoleFromBackend(user['adminRole'])
        : null;
    final roles = _rolesFromBackend(user['roles']);
    return AuthSession(
      role: role,
      method: method,
      adminRole: adminRole,
      userId: user['id'] is String ? user['id']! as String : null,
      name: user['name'] is String ? user['name']! as String : null,
      email: user['email'] is String ? user['email']! as String : null,
      phone: user['phone'] is String ? user['phone']! as String : null,
      avatarUrl: user['avatarUrl'] is String
          ? user['avatarUrl']! as String
          : null,
      roles: roles.isEmpty
          ? (fallbackRoles.isEmpty ? [role] : fallbackRoles)
          : roles,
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

  String _roleToBackend(UserRole role) => switch (role) {
    UserRole.customer => 'customer',
    UserRole.vendor => 'vendor',
    UserRole.deliveryPartner => 'driver',
    UserRole.admin => 'admin',
  };

  List<UserRole> _rolesFromBackend(Object? value) {
    if (value is! List) return [];
    return value
        .map((role) => role is String ? _roleFromBackend(role) : null)
        .whereType<UserRole>()
        .toSet()
        .toList();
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

  AuthException _authException(DioException error) {
    final data = error.response?.data;
    if (data is Map && data['code'] == 'ACCOUNT_EXISTS') {
      return const AccountExistsException();
    }
    if (data is Map && data['code'] == 'EMAIL_VERIFICATION_REQUIRED') {
      return const EmailVerificationRequiredException();
    }
    return AuthException(_serverMessage(error));
  }
}
