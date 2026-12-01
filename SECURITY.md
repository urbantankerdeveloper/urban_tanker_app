# Mobile Security Guidelines

## Secrets and storage

- Keep signing keys, `key.properties`, `local.properties`, Google/Firebase service files and provider secrets out of Git.
- Store access/refresh tokens, MPIN hashes and session PII in `flutter_secure_storage`.
- Do not add secrets to `--dart-define` unless they are public restricted identifiers.

## Network and platform

- Production API traffic must use HTTPS. Android cleartext traffic and iOS arbitrary loads must remain disabled.
- Restrict Google Maps keys by Android package/SHA-1, iOS bundle ID and web referrer.
- Release builds must use R8/ProGuard and Dart obfuscation with split debug information stored outside the app package.

## Sensitive UI

- Use `FLAG_SECURE` for sensitive Android screens.
- Avoid logging tokens, passwords, OTPs or PII. Keep debug logs behind `kDebugMode`.
- MPIN and biometric unlock must remain local UI guards backed by secure, salted hashed credentials.

## Release verification

- Run `flutter analyze`, `flutter test`, Android release/build checks and iOS signing checks before release.
- Review exported components, deep links, backup settings and manifest permissions for every release.
