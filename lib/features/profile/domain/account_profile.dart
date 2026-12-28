import 'dart:typed_data';

class AccountProfile {
  const AccountProfile({
    required this.name,
    required this.email,
    required this.phone,
    required this.phoneVerified,
    this.avatarUrl,
  });

  factory AccountProfile.fromJson(Map<String, Object?> json) => AccountProfile(
    name: json['name'] is String ? json['name']! as String : '',
    email: json['email'] is String ? json['email']! as String : '',
    phone: json['phone'] is String ? json['phone']! as String : '',
    phoneVerified: json['phoneVerified'] == true,
    avatarUrl: json['avatarUrl'] is String
        ? json['avatarUrl']! as String
        : null,
  );

  final String name;
  final String email;
  final String phone;
  final bool phoneVerified;
  final String? avatarUrl;
}

abstract interface class AccountProfileRepository {
  Future<AccountProfile> getProfile();

  Future<String> requestPhoneOtp(String phone);

  Future<void> verifyPhoneOtp({
    required String phone,
    required String challengeId,
    required String code,
  });

  Future<String> requestEmailOtp(String email);

  Future<void> verifyEmailOtp({
    required String email,
    required String challengeId,
    required String code,
  });

  Future<AccountProfile> updateProfile({
    required String name,
    String? email,
    String? phone,
    String? phoneChallengeId,
    String? emailChallengeId,
  });

  Future<String> updateAvatar(Uint8List jpegBytes);
}

final class ProfileRequestException implements Exception {
  const ProfileRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}
