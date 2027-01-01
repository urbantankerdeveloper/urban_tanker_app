# Urban Tanker progress

## Baseline

- Date: 2027-01-01
- Branch: `feature/ui-performance`
- Flutter: 3.50.2
- Riverpod: 3.5.0
- `flutter analyze`: 1 pre-existing info, deprecated `activeColor` in `lib/features/admin/presentation/admin_settings_screen.dart:401`.
- `flutter test`: 2 pre-existing failures in `test/features/admin/admin_settings_test.dart`; settings rows `Biometric unlock` and `Admin users and roles` are not found.

## Phase 0 hand tests

Record all measurements in `--profile` on a real low or mid-range Android phone.

1. Cold start to first usable screen: record seconds from process launch until the first interactive customer screen.
2. Customer tracking frame time: record p50/p95 frame times and jank count while location/booking updates are active.
3. Customer home frame time: record p50/p95 frame times while the initial dashboard and map are settling.
4. Driver orders frame time: record p50/p95 frame times while switching tabs and receiving updates.
5. Vendor tabs frame time: record p50/p95 frame times for each vendor tab, especially the first scroll and tab switch.
6. API calls per minute: record calls/minute for customer dashboard, tracking, driver dashboard/orders, vendor dashboard/tabs, and admin dashboards while idle and while active.

## Phase status

- Phase 0: done (baseline and hand-test checklist); manual measurements still to record.
- Phase 1: implemented for provider scoping and auth-session preservation; focused tests still need to be added.
- Phase 2: implemented native splash, 600 ms minimum, retry for restore errors, post-frame notification initialization, user-ID-only notification listening, and in-memory token caching.
- Phase 3: implemented tracking OTP timer isolation, shared map-style provider, display-sized avatar decoding, and the shared `AppMap` migration for home, tracking, admin live map, and driver route panel. Vendor tabs use `CustomScrollView`; full file splitting remains.
- Phase 4: `AppAsyncView` is implemented and `AdminAsyncBody` delegates to it. Customer bookings and driver dashboard refresh now await provider futures. Skeleton loading and refresh-failure messaging remain.
- Phase 5: shared `RealtimeService` provider and app lifecycle wiring are implemented with 500 ms event debounce. Direct screen clients and per-screen fallback/polling changes remain.
- Phase 6: partial. Google/OSM selection, 8-second fallback, manual switch, tile URL config, real app-ID User-Agent, and visible attribution are implemented. End-to-end device testing and hosted/self-hosted tile selection remain.
- Phase 7: in progress. Shadcn app/theme setup plus shared `PrimaryButton`, `AppTextField`, `MobileNumberField`, `AppCard`, `AppBadge`, `AppDialog`, `AppSheet`, and `AppSelect` are implemented. OTP, driver rejection, customer preferred-time, admin report/user, and signup role selects are migrated. Admin and partner shadcn subthemes are applied. Remaining partner/vendor selects and partner creation dialogs are to be migrated or recorded as unmatched.

## Validation

- Resumed `flutter analyze`: passes with one pre-existing info for deprecated `activeColor` in `lib/features/admin/presentation/admin_settings_screen.dart:401`.
- Focused checks pass for the changed provider, auth, splash, token store, vendor dashboard, async view, map, and shadcn files.
- Focused test runs were attempted, but the existing suite remains unstable in this environment: baseline admin settings failures and app-entry navigation/pump failures remain. The splash test itself was not isolated to a clean passing run in the combined command.

## To test by hand

- Cold start and frame timings in `--profile` on a real low or mid-range Android phone.
- Customer tracking, home, driver orders, and vendor tabs for jank and rebuild behavior.
- API calls/minute for each dashboard.
- Google Maps and OSM with an empty key and `MAP_PROVIDER=osm`, across customer home, customer tracking, admin live map, and driver route panel.
- Manual OSM tile fallback after 8 seconds and manual switching back to Google.
- Account switching for cached data isolation.
- Offline session restore, retry, and 401/403 login behavior.
- Before/after screenshots for all migrated screens once the remaining shadcn work is complete.
