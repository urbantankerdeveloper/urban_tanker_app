# Contributing

## Project conventions

- Keep code under `lib/app`, `lib/core`, and `lib/features/<feature>`.
- Use `snake_case.dart` file names and one public widget per file.
- Keep presentation code dependent on domain interfaces, not data sources.
- Expose dependencies through Riverpod providers; keep widgets free of
  networking and business rules.
- Use immutable domain objects and typed failures.
- Keep user-facing copy in the feature presentation layer until localization
  resources are introduced.
- Do not add credentials, API keys, personal data, or PDF sample records to
  source code.
- Add future sign-in providers through `AuthRepository`; Google sign-in is
  intentionally not implemented.

## Local checks

Run these commands from the project root:

```powershell
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
```

For local UI work, enable the explicitly mocked auth repository with
`flutter run --dart-define=MOCK_AUTH=true`. Mock auth is disabled by default;
do not enable it for release builds. API and Maps configuration are supplied
through `API_BASE_URL`, `SOCKET_BASE_URL`, and `GOOGLE_MAPS_API_KEY` Dart
defines.

The approved Urban Tanker palette is documented in
[`docs/design_tokens.md`](docs/design_tokens.md). The design PDFs are stored in
[`design/`](design/); measure a screen from its source page before tuning
spacing, radii, shadows, or typography.

Backend work in `ut_landing` is outside the mobile repository and remains
deferred until the approved backend-integration phase.
