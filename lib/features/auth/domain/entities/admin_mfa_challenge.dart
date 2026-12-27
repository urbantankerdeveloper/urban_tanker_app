import 'auth_session.dart';

class AdminMfaChallenge {
  const AdminMfaChallenge({
    required this.challengeId,
    required this.emailHint,
    required this.firstFactorMethod,
    required this.expiresInSeconds,
  });

  final String challengeId;
  final String emailHint;
  final AuthMethod firstFactorMethod;
  final int expiresInSeconds;
}
