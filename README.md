# Urban Tanker

Flutter application for Urban Tanker customers, vendors, and delivery
partners. The project uses Riverpod, GoRouter, Dio, secure token storage,
Google Maps for all maps and tracking, and Razorpay.

## Run locally

Install Flutter 3.50 or newer, then restore packages:

```powershell
flutter pub get
```

The app loads client configuration from `.env` using `flutter_dotenv`. It uses
`http://localhost:8080/api` in development and
`https://api.urbantanker.in/api` in release builds. Override `API_BASE_URL` in
`.env` when using a different backend; include its `/api` path. The run helper
generates a sanitized runtime env asset from the client settings only.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\run_flutter.ps1
```

The API base URL serves authentication, bookings, plans, payments, tracking,
vendor operations, and vendor-linked delivery-partner workflows.
`SOCKET_BASE_URL` is used for authenticated driver offer and assignment updates.

## Appearance

Dark mode is a saved app-wide preference. Customers can change it from Account
or Edit profile, vendors and drivers from Edit profile, and administrators
from Settings.

Driver registration and operations require backend migrations
`004_delivery_partner_api.sql` and `005_driver_order_issues.sql` to be applied
first. Registration links a verified phone to an existing, approved vendor
driver record. The API provides expiring offers, reasoned rejection, assigned
trip lifecycle, 4-digit delivery verification, live location, and issue
reporting. Android uses a location foreground service during active trips;
iOS requires Always location permission for background updates. Notification
taps open driver offers or assigned orders when their payload includes a
booking ID; customer notifications continue to open tracking.

Google Maps is used for all app maps, including customer home, admin live maps,
driver routes, and customer tracking. Android reads its native key from
`GOOGLE_MAPS_API_KEY` at Gradle build time. For iOS, set that Xcode build
setting so `Info.plist` can substitute it. Restrict each key to the
appropriate Maps SDK and app bundle identifier/package. Maps require a valid
Google Maps key; they do not switch to another provider when the key is
missing or the service is unavailable.

## Build an Android APK

Set `API_BASE_URL` to `https://api.urbantanker.in/api` and add a Google Maps
Android key to `GOOGLE_MAPS_API_KEY` in your local, Git-ignored `.env` file.
For Android release builds, configure Flutter to use Android Studio's bundled
JDK (the current Android lint tasks fail under the project's JDK 17 setup):

```powershell
flutter config --jdk-dir="$env:ProgramFiles\Android\Android Studio\jbr"
```

Then build from the project root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\run_flutter.ps1 -Action build
```

The helper injects the Maps key for Android and generates the runtime
configuration used by the app. Android Gradle builds also fall back to the key
in the local `.env` or generated runtime config when the environment variable
isn't set. The APK is written to
`build\app\outputs\flutter-apk\app-release.apk`. Restrict the key to the Maps
SDK for Android, package `in.urbantanker.urban_tanker_app`, and the signing
certificate SHA-1. The release build is signed using `android/key.properties`
or the `ANDROID_KEYSTORE_FILE`, `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
and `ANDROID_KEY_PASSWORD` environment variables. Keep the keystore and
passwords outside source control and verify the APK signature before
distribution.

## Mobile push notifications

The app uses the existing backend OneSignal integration (which uses FCM on
Android and APNs on iOS). Set the public OneSignal app ID in `.env`:

```env
ONESIGNAL_APP_ID=your-onesignal-app-id
```

The app requests notification permission after sign-in, registers the
OneSignal subscription with the authenticated `POST /api/devices/register`
endpoint, refreshes changed subscriptions, and deactivates the device on
sign-out. Notification taps open the related customer booking or delivery
partner order when a `bookingId` is included, otherwise they open the signed-in
role's home screen.

Configure Android FCM credentials and iOS APNs credentials in the OneSignal
dashboard, and enable the Push Notifications capability for the iOS app in
Xcode. The backend must also have `ONESIGNAL_APP_ID` and
`ONESIGNAL_REST_API_KEY` configured. These provider settings are required for
delivery; a successful Flutter build alone does not verify push delivery.

The local `.env` is ignored by Git. Copy `.env.example` to `.env`, then run from
a terminal with the helper. It creates the dotenv asset, supplies the Android
Maps key to Gradle, and cleans up the generated Web Maps loader after Web runs:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\run_flutter.ps1
```

To run Flutter Web in Chrome, use the browser-restricted key from `.env`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tool\run_flutter.ps1 -Web
```

For a fresh checkout, copy `.env.example` to `.env` and add the Android and
browser-restricted keys. The VS Code launch configurations forward the
appropriate key as a Dart define. For debugging, load both local values into
the VS Code process before starting VS Code:

```powershell
$maps = Get-Content .env -Raw | ConvertFrom-StringData
$env:GOOGLE_MAPS_API_KEY = $maps.GOOGLE_MAPS_API_KEY
code .
```

Restart VS Code after changing the keys. Restrict the web key by HTTP referrer;
use an iOS-specific key if enabling Maps on iOS.

The Razorpay key ID and secret belong in backend configuration. The app obtains
the public key ID and payment order details from the API; do not put payment
secrets in Dart defines or source control.

Mock authentication is disabled by default. For local UI testing only, run:

```powershell
flutter run --dart-define=MOCK_AUTH=true
```

Use these test-only partner accounts:

| Role | Login | Password |
| --- | --- | --- |
| Vendor | `vendor@urbantanker.in` | `VendorTestOnly123!` |
| Driver | `partner@urbantanker.in` | `DriverTestOnly123!` |

The Flutter app has no Admin workspace; use the web portal's Admin test login
for that role. Mock sessions never access the API, and API-backed screens may
show unavailable states. Mock authentication is forcibly disabled in release
builds, even if the define is supplied.

## Validation

```powershell
dart format --set-exit-if-changed lib test
flutter analyze
flutter test
flutter build apk --debug
```

See [`CONTRIBUTING.md`](CONTRIBUTING.md), the approved
[`design tokens`](docs/design_tokens.md), the
[`backend analysis`](docs/backend_analysis.md), and the PDFs in [`design/`](design/).
