import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/core/storage/session_token_store.dart';
import 'package:urban_tanker_app/features/auth/data/api_auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/auth_repository.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_result.dart';
import 'package:urban_tanker_app/features/auth/domain/entities/auth_session.dart';

void main() {
  test('sends a mobile number in the phone login field', () async {
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
      ..httpClientAdapter = _StubAdapter((request) {
        requests.add(request);
        return _jsonResponse({
          'accessToken': 'access',
          'refreshToken': 'refresh',
          'user': {
            'id': 'user-1',
            'name': 'A Customer',
            'role': 'customer',
            'roles': ['customer'],
          },
        });
      });
    final repository = ApiAuthRepository(dio: dio, tokens: _MemoryTokenStore());

    await repository.signInWithPassword(
      identifier: '9876543210',
      password: 'password8',
    );

    expect(requests.single.path, '/auth/login');
    expect(requests.single.data, {
      'phone': '9876543210',
      'password': 'password8',
    });
  });

  test('sign-in reports when an account must verify email first', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
      ..httpClientAdapter = _StubAdapter(
        (_) => _jsonResponse({
          'code': 'EMAIL_VERIFICATION_REQUIRED',
          'error': 'Verify your email before signing in.',
        }, statusCode: 403),
      );
    final repository = ApiAuthRepository(dio: dio, tokens: _MemoryTokenStore());

    await expectLater(
      repository.signInWithPassword(
        identifier: 'pending@example.com',
        password: 'password8',
      ),
      throwsA(isA<EmailVerificationRequiredException>()),
    );
  });

  test('admin MFA login verifies the challenge before saving a session', () async {
    final requests = <RequestOptions>[];
    final tokens = _MemoryTokenStore();
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
      ..httpClientAdapter = _StubAdapter((request) {
        requests.add(request);
        if (request.path == '/auth/login') {
          return _jsonResponse({
            'mfaRequired': true,
            'challengeId': 'admin-mfa-challenge',
            'emailHint': 'a***@example.com',
            'expiresInSeconds': 600,
          }, statusCode: 202);
        }
        return _jsonResponse({
          'accessToken': 'admin-access',
          'refreshToken': 'admin-refresh',
          'user': {
            'id': 'admin-1',
            'name': 'Admin User',
            'email': 'admin@example.com',
            'role': 'admin',
            'adminRole': 'super_admin',
            'roles': ['admin'],
          },
        });
      });
    final repository = ApiAuthRepository(dio: dio, tokens: tokens);

    final result = await repository.signInWithPassword(
      identifier: 'admin@example.com',
      password: 'password8',
    );

    expect(result, isA<AdminMfaRequired>());
    final challenge = (result as AdminMfaRequired).challenge;
    expect(challenge.challengeId, 'admin-mfa-challenge');
    expect(challenge.emailHint, 'a***@example.com');
    expect(challenge.expiresInSeconds, 600);
    expect(tokens.accessToken, isNull);
    expect(tokens.refreshToken, isNull);

    final session = await repository.verifyAdminMfa(
      challenge: challenge,
      code: '123456',
    );

    expect(requests.map((request) => request.path), [
      '/auth/login',
      '/auth/email/admin-mfa/verify-otp',
    ]);
    expect(requests.last.data, {
      'challengeId': 'admin-mfa-challenge',
      'otp': '123456',
    });
    expect(session.role, UserRole.admin);
    expect(session.adminRole, AdminRole.superAdmin);
    expect(tokens.accessToken, 'admin-access');
    expect(tokens.refreshToken, 'admin-refresh');
  });

  test(
    'signup maps the delivery role and stores the returned session',
    () async {
      final requests = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
        ..httpClientAdapter = _StubAdapter((request) {
          requests.add(request);
          return _jsonResponse({
            'accessToken': 'access',
            'refreshToken': 'refresh',
            'user': {
              'id': 'user-1',
              'name': 'A Driver',
              'role': 'driver',
              'roles': ['driver'],
              'adminRole': null,
              'avatarUrl': 'https://images.example.test/avatar.jpg',
            },
          });
        });
      final tokens = _MemoryTokenStore();
      final repository = ApiAuthRepository(dio: dio, tokens: tokens);

      final result = await repository.signUp(
        name: ' A Driver ',
        phone: '9876543210',
        email: ' driver@example.com ',
        password: 'password8',
        role: UserRole.deliveryPartner,
        phoneChallengeId: 'phone-challenge',
        phoneOtp: '123456',
        emailChallengeId: 'email-challenge',
        emailOtp: '654321',
      );

      expect(requests.single.path, '/auth/signup');
      expect(requests.single.data, {
        'name': 'A Driver',
        'phone': '9876543210',
        'email': 'driver@example.com',
        'password': 'password8',
        'role': 'driver',
        'phoneChallengeId': 'phone-challenge',
        'phoneOtp': '123456',
        'emailChallengeId': 'email-challenge',
        'emailOtp': '654321',
      });
      expect(result.session?.role, UserRole.deliveryPartner);
      expect(result.session?.adminRole, isNull);
      expect(result.session?.roles, [UserRole.deliveryPartner]);
      expect(
        result.session?.avatarUrl,
        'https://images.example.test/avatar.jpg',
      );
      expect(tokens.accessToken, 'access');
      expect(tokens.refreshToken, 'refresh');
    },
  );

  test(
    'signup can defer email verification without creating a session',
    () async {
      final requests = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
        ..httpClientAdapter = _StubAdapter((request) {
          requests.add(request);
          return _jsonResponse({'emailVerificationRequired': true});
        });
      final tokens = _MemoryTokenStore();
      final repository = ApiAuthRepository(dio: dio, tokens: tokens);

      final result = await repository.signUp(
        name: 'A Customer',
        phone: '9876543210',
        email: 'customer@example.com',
        password: 'password8',
        role: UserRole.customer,
        phoneChallengeId: 'phone-challenge',
        phoneOtp: '123456',
      );

      expect(result.emailVerificationRequired, isTrue);
      expect(result.session, isNull);
      expect(requests.single.data, {
        'name': 'A Customer',
        'phone': '9876543210',
        'email': 'customer@example.com',
        'password': 'password8',
        'role': 'customer',
        'phoneChallengeId': 'phone-challenge',
        'phoneOtp': '123456',
      });
      expect(tokens.accessToken, isNull);
      expect(tokens.refreshToken, isNull);
    },
  );

  test(
    'signup turns ACCOUNT_EXISTS into an actionable auth exception',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
        ..httpClientAdapter = _StubAdapter(
          (_) => _jsonResponse({
            'code': 'ACCOUNT_EXISTS',
            'error': 'This mobile number or email already exists. Sign in to add this role.',
          }, statusCode: 409),
        );
      final repository = ApiAuthRepository(
        dio: dio,
        tokens: _MemoryTokenStore(),
      );

      await expectLater(
        repository.signUp(
          name: 'A Customer',
          phone: '9876543210',
          email: 'customer@example.com',
          password: 'password8',
          role: UserRole.customer,
          phoneChallengeId: 'phone-challenge',
          phoneOtp: '123456',
          emailChallengeId: 'email-challenge',
          emailOtp: '654321',
        ),
        throwsA(isA<AccountExistsException>()),
      );
    },
  );

  test('requests an email signup verification code', () async {
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
      ..httpClientAdapter = _StubAdapter((request) {
        requests.add(request);
        return _jsonResponse({'challengeId': 'email-challenge'});
      });
    final repository = ApiAuthRepository(dio: dio, tokens: _MemoryTokenStore());

    await expectLater(
      repository.requestSignupEmailOtp(email: ' user@example.com '),
      completion('email-challenge'),
    );
    expect(requests.single.path, '/auth/email/signup/request-otp');
    expect(requests.single.data, {'email': 'user@example.com'});
  });

  test('verifies a deferred signup email and stores its session', () async {
    final requests = <RequestOptions>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
      ..httpClientAdapter = _StubAdapter((request) {
        requests.add(request);
        return _jsonResponse({
          'accessToken': 'access',
          'refreshToken': 'refresh',
          'user': {
            'id': 'user-1',
            'name': 'A Customer',
            'email': 'customer@example.com',
            'role': 'customer',
            'roles': ['customer'],
          },
        });
      });
    final tokens = _MemoryTokenStore();
    final repository = ApiAuthRepository(dio: dio, tokens: tokens);

    final result = await repository.verifySignupEmail(
      email: ' customer@example.com ',
      challengeId: 'email-challenge',
      code: '654321',
    );

    expect(requests.single.path, '/auth/email/verify-otp');
    expect(requests.single.data, {
      'email': 'customer@example.com',
      'challengeId': 'email-challenge',
      'otp': '654321',
    });
    expect(result.session?.role, UserRole.customer);
    expect(result.approvalPending, isFalse);
    expect(tokens.accessToken, 'access');
    expect(tokens.refreshToken, 'refresh');
  });

  test(
    'adding a role selects it and maps driver to the backend role',
    () async {
      final requests = <RequestOptions>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example'))
        ..httpClientAdapter = _StubAdapter((request) {
          requests.add(request);
          if (request.path == '/auth/roles') {
            return _jsonResponse({
              'roles': ['customer', 'driver'],
            });
          }
          return _jsonResponse({
            'user': {
              'id': 'user-1',
              'role': 'driver',
              'roles': ['customer', 'driver'],
              'adminRole': null,
            },
          });
        });
      final repository = ApiAuthRepository(
        dio: dio,
        tokens: _MemoryTokenStore(),
      );

      final session = await repository.addRole(UserRole.deliveryPartner);

      expect(requests.map((request) => request.path), [
        '/auth/roles',
        '/auth/select-role',
      ]);
      expect(requests.map((request) => request.data), [
        {'role': 'driver'},
        {'role': 'driver'},
      ]);
      expect(session.role, UserRole.deliveryPartner);
      expect(session.roles, [UserRole.customer, UserRole.deliveryPartner]);
    },
  );
}

ResponseBody _jsonResponse(Map<String, Object?> body, {int statusCode = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.respond);

  final ResponseBody Function(RequestOptions request) respond;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => respond(options);

  @override
  void close({bool force = false}) {}
}

class _MemoryTokenStore extends SessionTokenStore {
  _MemoryTokenStore() : super(const FlutterSecureStorage());

  String? accessToken;
  String? refreshToken;

  @override
  Future<String?> readAccessToken() async => accessToken;

  @override
  Future<String?> readRefreshToken() async => refreshToken;

  @override
  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    this.accessToken = accessToken;
    this.refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
  }
}
