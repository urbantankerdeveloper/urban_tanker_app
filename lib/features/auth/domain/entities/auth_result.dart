import 'admin_mfa_challenge.dart';
import 'auth_session.dart';

sealed class AuthResult {
  const AuthResult();
}

final class Authenticated extends AuthResult {
  const Authenticated(this.session);

  final AuthSession session;
}

final class AdminMfaRequired extends AuthResult {
  const AdminMfaRequired(this.challenge);

  final AdminMfaChallenge challenge;
}
