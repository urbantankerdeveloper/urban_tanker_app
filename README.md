# Urban Tanker mobile app

This is the native Flutter application for Urban Tanker. It is intentionally a
standalone sibling of `ut_landing`; the website remains the source of truth for
the REST and Socket.IO contracts.

## Requirements

- Flutter stable with Dart 3.9 or newer
- Android SDK with API 30 installed for the Android target
- macOS/Xcode for iOS builds (the iOS deployment target is 15.0)

Android builds and Flutter tests can be run from a Flutter-enabled development
machine. iOS builds, signing, and store validation require macOS and Xcode.

## Android release signing

Release builds require a production keystore and never fall back to the debug
signing key. Copy `android/key.properties.example` to
`android/key.properties`, replace its placeholder values, and keep both
`key.properties` and the keystore outside source control. Production signing
credentials should be injected securely in CI rather than written to logs.

## Run

```powershell
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api --dart-define=GOOGLE_MAPS_API_KEY=$env:GOOGLE_MAPS_API_KEY
```

For a physical device, replace `10.0.2.2` with a host address reachable from
the device. The production API defaults to
`https://api.urbantanker.in/api`; Socket.IO derives its origin from
`API_BASE_URL`. To roll back to Render, pass
`--dart-define=API_BASE_URL=https://urban-tanker-backend.onrender.com/api`.
Set `--dart-define=API_BASE_URL=<backend-url>/api` when running or building to
choose another backend. Admin Platform diagnostics is shown in Settings by
default; hide it with `--dart-define=SHOW_PLATFORM_DIAGNOSTICS=false`.

The multi-service order experience is opt-in in both the backend and mobile
build. Enable the backend `MULTI_SERVICE_ORDERS_ENABLED` setting and build the
app with `--dart-define=MULTI_SERVICE_ORDERS_ENABLED=true`. The API client
sends `X-App-Version`; its default is the current `pubspec.yaml` version
(`1.1.0`). Set `--dart-define=APP_VERSION=<semver>` when producing a release
with a different version so the backend minimum-version check stays accurate.

Google Maps is the primary mobile map provider. Configure a restricted
platform key in the native project and pass that same key at build time as
`--dart-define=GOOGLE_MAPS_API_KEY=<key>` so the Flutter app selects Google
Maps. Android reads `MAPS_API_KEY` from `android/local.properties`; iOS reads
`GOOGLE_MAPS_API_KEY` from `ios/Flutter/Maps.xcconfig`. If Google Maps cannot
initialize, the app falls back to OpenStreetMap/CARTO. See
`../ut_landing/README.md#maps` for shared provider behavior and web setup.

The app uses the server response to determine the role. Role selection is not
available in the client. Access tokens are stored in platform secure storage;
no Supabase secret or service-role key belongs in this project.

The backend `GET /api/config/flags` response is the source of truth for the
admin role switcher and role management flags. Both are off by default and
must remain off until their server authorization and client flows have been
fully deployed and verified; build-time Flutter defines do not enable them.

State is coordinated with Riverpod, using the existing `ChangeNotifier`
controller as the single session/theme source. FlexColorScheme provides the
open-source Material 3 theme foundation while preserving the Urban Tanker
palette and semantic light/dark surfaces.

The redesigned UI is enabled by default. To use the legacy theme and routes,
run with `--dart-define=NEW_UI_ENABLED=false`. The redesign applies the new
design tokens and light/dark theme, and shows the branded splash during local
app initialization.

Native authentication uses the `/api/auth/mobile-refresh` endpoint. Access and
rotated refresh tokens are stored separately in secure platform storage. The
browser cookie refresh flow remains on `/api/auth/refresh`; the mobile endpoint
does not expose refresh tokens to browser clients.

Customer bookings are backed by `/api/customer/orders` and the booking detail
view uses the ownership-checked
`/api/customer/orders/:orderId/tracking` endpoint. Riverpod provides loading,
empty, error, refresh, and detail tracking states; the app does not fabricate
tracking data when the server has no vendor location yet.

The customer Account tab now reads the authenticated profile, saved addresses,
wallet transactions, invoices, subscriptions, and support requests from the
existing `/api/customer/*` and `/api/support/requests` endpoints. Each section
has independent Riverpod loading, empty, error, and retry states. Payment
top-up remains read-only until a native payment flow is available; account
mutations use dedicated forms, confirmation, and post-mutation provider
invalidation so the app does not claim success without a server response.

The account area now also supports:

- Profile editing through `PATCH /api/customer/profile`.
- Address creation and confirmed deletion through the customer address APIs.
- Support request creation through `POST /api/support/requests`.
- Subscription status changes through the ownership-scoped subscription API.
- Invoice detail retrieval through the authenticated invoice download endpoint.

Wallet entries remain read-only. Wallet top-up must be implemented with a native
Razorpay/OS payment flow and server verification before enabling any payment
button in the mobile app.

The native client uses authenticated customer, vendor, admin, and
dispatcher-scoped notification inbox endpoints. Dispatcher inbox and push
events cover new bookings and booking status changes. OneSignal subscription
registration and server-side push delivery are implemented.
Production delivery still requires `ONESIGNAL_APP_ID` in the mobile release
build, `ONESIGNAL_APP_ID` and `ONESIGNAL_REST_API_KEY` in the backend
environment, and working Android/iOS push credentials in the OneSignal
dashboard. Verify permission prompts and push delivery on real devices.
Never add provider secrets or service-account files to this project.

The vendor workspace can upload documents through the authenticated signed
upload endpoint, capture an optional delivery-proof photo, and explicitly
start background location tracking for an active delivery. Location is sent
every 30 seconds and stops on delivery completion, cancellation, sign-out, or
permission loss. Android uses a foreground-service notification; iOS uses
background location mode. Always-location permission is required, so explain
the delivery-sharing purpose clearly in store disclosures and verify the
permission flow on real devices. OS force-stop or termination can still stop
tracking until the vendor reopens the app.

Vendor route-status changes (`en_route` and `arrived`) are stored in encrypted
device storage when offline and replayed when connectivity returns. The server
applies them only if the original status is still current; conflicts remain
visible for manual review. Acceptance, rejection, and delivery verification
are not replayed. The API requires the reviewed incremental migration
`002_transition_booking_expected_status.sql` before these replay endpoints can
apply queued transitions. The platform file picker is used without broad
storage access.

## Native handoff

Run `flutter create . --platforms=android,ios` once on a Flutter-enabled
machine if the generated Runner/Gradle wrapper files are not present. Preserve
the `minSdk` and iOS deployment target from this repository when regenerating.
Then run:

```bash
flutter analyze
flutter test
flutter build apk --debug --dart-define=API_BASE_URL=https://api.example.com/api
```

iOS simulator, signing, archiving, APNs configuration, and store validation
require macOS and Xcode and have not been claimed as verified from Windows.

## Release builds

Release builds are obfuscated and keep the Dart symbol files out of the app.
Keep the `build/symbols/` folder with the release build so crash reports can be
symbolicated, and do not ship it inside the app or the repository.
For Google Maps to be selected, also pass
`--dart-define=GOOGLE_MAPS_API_KEY=<platform-key>` using the same restricted
key configured in the Android or iOS native project. Inject it from the
environment or CI secret; without it, the app uses the OpenStreetMap fallback.

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols/android --dart-define=API_BASE_URL=https://api.urbantanker.in/api
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols/android --dart-define=API_BASE_URL=https://api.urbantanker.in/api
flutter build ipa --release --obfuscate --split-debug-info=build/symbols/ios --dart-define=API_BASE_URL=https://api.urbantanker.in/api
```

The `ipa` command requires macOS and Xcode.

## Production release checks

GitHub Actions runs Flutter analysis and tests, builds an Android debug APK,
and compiles an unsigned iOS simulator app on macOS. Run the
`Android release build` workflow manually to produce a signed Android App
Bundle. Configure these GitHub Actions secrets in the `production` environment:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`
- `GOOGLE_MAPS_API_KEY` (optional; use the restricted Android/iOS key)
- `ONESIGNAL_APP_ID` (required to enable native push registration)

The workflow retains the obfuscated Android symbol files as a separate
artifact. Keep them securely with the release; do not publish them with the
app. The release workflow builds an artifact only; Play Console review,
rollout, signing-key custody/backups, and any staged rollout remain operator
tasks. iOS App Store/TestFlight signing and release still require Apple
certificates, provisioning profiles, team configuration, and a macOS/Xcode
release process. Increment `version:` in `pubspec.yaml` for each store release
and check that the resulting Android version code and iOS build number are
accepted by their stores.

Before release, verify production API readiness at
`https://api.urbantanker.in/health/ready`, test account/OTP and booking flows
with production provider credentials, and confirm the store listing, privacy
policy, support contact, data-safety declarations, and rollback procedure.
These external service and store-console settings are not validated by CI.
