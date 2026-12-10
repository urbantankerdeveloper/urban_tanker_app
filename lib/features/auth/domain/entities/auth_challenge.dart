import 'auth_session.dart';

class AuthChallenge {
  const AuthChallenge({
    required this.challengeId,
    required this.phoneNumber,
    required this.role,
  });

  final String challengeId;
  final String phoneNumber;
  final UserRole role;
}
