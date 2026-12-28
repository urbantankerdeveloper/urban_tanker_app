import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:urban_tanker_app/features/profile/data/api_account_profile_repository.dart';

void main() {
  test('uploads JPEG bytes as the profile avatar', () async {
    RequestOptions? request;
    final bytes = Uint8List.fromList([0xff, 0xd8, 0xff, 0x00]);
    final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
    dio.httpClientAdapter = _StubAdapter((options) {
      request = options;
      return _jsonResponse({
        'avatarUrl': 'https://images.example.test/avatar.jpg',
      });
    });
    final repository = ApiAccountProfileRepository(dio);

    final avatarUrl = await repository.updateAvatar(bytes);

    expect(avatarUrl, 'https://images.example.test/avatar.jpg');
    expect(request?.path, '/customer/profile/avatar');
    expect(request?.data, bytes);
    expect(request?.contentType, 'image/jpeg');
  });

  test(
    'verifies a phone code using the authenticated booking OTP route',
    () async {
      RequestOptions? request;
      final dio = Dio(BaseOptions(baseUrl: 'https://api.example.test'));
      dio.httpClientAdapter = _StubAdapter((options) {
        request = options;
        return _jsonResponse({'verified': true});
      });
      final repository = ApiAccountProfileRepository(dio);

      await repository.verifyPhoneOtp(
        phone: '9876543210',
        challengeId: 'phone-challenge',
        code: '123456',
      );

      expect(request?.path, '/auth/guest/verify-phone');
      expect(request?.data, {
        'phone': '9876543210',
        'challengeId': 'phone-challenge',
        'otp': '123456',
      });
    },
  );
}

ResponseBody _jsonResponse(Map<String, Object?> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      200,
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
