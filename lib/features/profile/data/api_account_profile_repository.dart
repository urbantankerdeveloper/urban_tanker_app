import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/errors/api_failure.dart';
import '../domain/account_profile.dart';

class ApiAccountProfileRepository implements AccountProfileRepository {
  const ApiAccountProfileRepository(this._dio);

  final Dio _dio;

  @override
  Future<AccountProfile> getProfile() async {
    try {
      final response = await _dio.get<Object?>('/customer/profile');
      return AccountProfile.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<String> requestPhoneOtp(String phone) async {
    try {
      final response = await _dio.post<Object?>(
        '/auth/guest/request-otp',
        data: {'phone': phone},
      );
      final challengeId = _map(response.data)['challengeId'];
      if (challengeId is! String || challengeId.isEmpty) {
        throw const FormatException('The mobile code could not be prepared.');
      }
      return challengeId;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> verifyPhoneOtp({
    required String phone,
    required String challengeId,
    required String code,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        '/auth/guest/verify-phone',
        data: {'phone': phone, 'challengeId': challengeId, 'otp': code},
      );
      if (_map(response.data)['verified'] != true) {
        throw const FormatException('The mobile code could not be verified.');
      }
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<String> requestEmailOtp(String email) async {
    try {
      final response = await _dio.post<Object?>(
        '/auth/email/link/request-otp',
        data: {'email': email.trim()},
      );
      final challengeId = _map(response.data)['challengeId'];
      if (challengeId is! String || challengeId.isEmpty) {
        throw const FormatException('The email code could not be prepared.');
      }
      return challengeId;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<void> verifyEmailOtp({
    required String email,
    required String challengeId,
    required String code,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        '/auth/email/link/verify-otp',
        data: {'email': email.trim(), 'challengeId': challengeId, 'otp': code},
      );
      if (_map(response.data)['challengeId'] != challengeId) {
        throw const FormatException('The email code could not be verified.');
      }
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<AccountProfile> updateProfile({
    required String name,
    String? email,
    String? phone,
    String? phoneChallengeId,
    String? emailChallengeId,
  }) async {
    try {
      final data = <String, Object?>{'name': name.trim()};
      if (email != null && email.isNotEmpty) data['email'] = email.trim();
      if (phone != null) data['phone'] = phone;
      if (phoneChallengeId != null) {
        data['phoneVerificationChallengeId'] = phoneChallengeId;
      }
      if (emailChallengeId != null) {
        data['emailVerificationChallengeId'] = emailChallengeId;
      }
      final response = await _dio.patch<Object?>(
        '/customer/profile',
        data: data,
      );
      return AccountProfile.fromJson(_map(response.data));
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  @override
  Future<String> updateAvatar(Uint8List jpegBytes) async {
    try {
      final response = await _dio.post<Object?>(
        '/customer/profile/avatar',
        data: jpegBytes,
        options: Options(contentType: 'image/jpeg'),
      );
      final avatarUrl = _map(response.data)['avatarUrl'];
      if (avatarUrl is! String || avatarUrl.isEmpty) {
        throw const FormatException('The profile picture could not be saved.');
      }
      return avatarUrl;
    } on DioException catch (error) {
      throw _failure(error);
    }
  }

  ProfileRequestException _failure(DioException error) {
    final responseData = error.response?.data;
    if (responseData is Map && responseData['error'] is String) {
      return ProfileRequestException(responseData['error']! as String);
    }
    return ProfileRequestException(ApiFailure.fromDioException(error).message);
  }

  Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) return value;
    if (value is Map) return Map<String, Object?>.from(value);
    throw const FormatException('The profile response is invalid.');
  }
}
