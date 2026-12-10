# Urban Tanker backend analysis — Phase 0 and integration update

**Status: baseline analysis updated for additive independent-driver support.**

Backend reviewed at `D:\Dev\ut_landing` on branch
`feature/stepper-forms`. The worktree already contains staged deletions under
`SECURITY_AUDIT/`; they were left untouched.

## Executive summary

The existing backend is a Node.js 22, TypeScript, Express 5 API backed by
Supabase Auth, PostgreSQL, and Storage. Socket.IO is present; Redis is optional
for shared Socket.IO rooms and rate limits. Payments use Razorpay. Mobile push
uses OneSignal subscription IDs, with SMS/WhatsApp/email providers for
verification and notifications.

It already provides much of the customer and vendor foundation: password and
phone-OTP authentication, customer bookings and pricing, coupons, payments and
invoices, vendor fleet CRUD, booking status transitions, delivery verification,
location updates, documents, payouts, and notifications. Additive independent
driver support has since been implemented in backend routes and migrations.
The database role enum gains `driver`; existing vendor-owned driver records
remain distinct from independently authenticated driver profiles.

## Stack and structure

- `backend/src/server.ts`: Express API mounting, authentication, Socket.IO,
  CORS/security middleware, and background jobs.
- `backend/src/routes/`: auth, customer, vendor, partner onboarding, payments,
  devices, notifications, uploads, support, and admin endpoints.
- `backend/src/services/`: booking lifecycle, pricing, payments, realtime,
  push, notifications, and provider integrations.
- `backend/supabase/001_initial.sql`: consolidated canonical schema and
  functions. It explicitly drops/recreates the public schema and deletes
  application auth users; it is **not** a safe production upgrade path.
- Root and backend packages use Node 22, TypeScript, Vitest, and npm. Existing
  GitHub Actions workflows cover the web/backend project; no Flutter CI workflow
  is present.

## Existing API mapped to the app screens

Routes below are mounted under `/api`.

| App area / screens | Existing endpoints and behavior |
|---|---|
| Customer and partner login | `POST /auth/login` supports email or username plus password. `POST /auth/phone/request-otp` and `POST /auth/phone/verify-otp` provide phone-code login; codes are six digits. `POST /auth/signup`, `/auth/password-reset`, `/auth/password-update`, `/auth/refresh`, `/auth/mobile-refresh`, `/auth/me`, and `/auth/logout` support account/session flows. |
| Customer OTP booking verification | `POST /auth/guest/request-otp`, `/auth/guest/verify-otp`, and `/auth/guest/verify-phone`; email-code counterparts also exist. These are booking/guest verification flows, distinct from signed-in phone login. |
| Partner sign-in / registration | `POST /auth/partner/request-otp` and `/auth/partner/verify-otp` verify a code but do not return a signed-in partner session. `POST /partner/applications` and `/partner/documents/signed-url` support partner onboarding and uploads. Vendor signup is also supported through `/auth/signup`. |
| MPIN and profile preferences | `PUT`/`DELETE /auth/mpin` save or remove an MPIN; `GET`/`PATCH /auth/preferences` handle theme preference. There is no MPIN verification/unlock endpoint. |
| Customer home and booking | `GET /customer/services`, `/customer/pricing`, `/customer/pricing/me`, `/customer/offers`, `/customer/orders`, `/customer/addresses`; `POST /customer/orders/quote`, `/customer/orders`, `/customer/coupons/validate`; and address CRUD. Pricing/quotes are computed server-side. |
| Customer tracking and history | `GET /customer/orders/:orderId/tracking`, `/customer/orders/:orderId/tracking-link`, `/customer/invoices`, `/customer/invoices/:invoiceId/download`; `PATCH /customer/orders/:orderId/reschedule` and `/status`; `POST /customer/orders/:orderId/delivery-otp` and `/rating`. Public tracking uses `/public/tracking/*`, not the proposed driver deep link. |
| Customer payment | `POST /payment/razorpay/order`, `/payment/razorpay/verify`, `/payment/razorpay/webhook`; payment method and wallet routes are also present under `/customer`. `POST /payment/payments/:id/refund` is admin-only. |
| Vendor fleet dashboard | `GET /vendor/dashboard`, `/vendor/orders`, `/vendor/reports/sales`, `/vendor/vehicles`, `/vendor/drivers`, `/vendor/services`, `/vendor/payouts`, and `/vendor/earnings/accrued`. |
| Vendor order and assignment | `PATCH /vendor/orders/:id/transition` (and `/orders/:id`) supports actions/status and vehicle/driver assignment. `POST /vendor/location` records vehicle/vendor coordinates for an assigned booking. There is no separate driver-facing assignment acceptance endpoint. |
| Vendor vehicles, drivers, and documents | `POST`/`PATCH /vendor/vehicles`, `/vendor/drivers`, and `/vendor/documents`; list endpoints exist. `POST /uploads/signed-url` supports authenticated uploads. |
| Vendor delivery completion | `POST /vendor/orders/:id/delivery/verify` verifies the delivery code; this is callable in the vendor context, not an independent driver account. |
| Independent delivery partner | `POST /driver/register` requires a recently verified partner OTP and creates a pending account. Approved drivers use `GET /driver/dashboard`, `PATCH /driver/availability`, `POST /driver/orders/:id/accept`, `PATCH /driver/orders/:id/status`, `POST /driver/orders/:id/delivery/verify`, and `POST /driver/location`. Admin review is exposed at `GET /admin/independent-drivers` and `PATCH /admin/independent-drivers/:id/review`. |
| Notifications and support | Customer/vendor notification list/read and preference endpoints exist. Dispatcher inbox is under `/dispatcher/notifications`. `/support/requests` supports support requests. |
| Multi-service orders | Feature-gated `customer` and `vendor` multi-service routes use separate orders, items, fulfilments, and vendor offers. Vendor offer records have server `expires_at` and are expired by a periodic sweep. |
| Remaining app screens | Customer plan/history/account screens and core vendor/driver dashboards are implemented. Customer invoice/address flows, expanded vendor fleet management, and driver earnings/documents/profile still need design-matched implementation or should stay design-pending placeholders where the PDFs provide no screen. |

## Socket.IO and push today

**Socket setup**

- Socket.IO authenticates the handshake using `handshake.auth.token`, resolved
  against Supabase Auth.
- Current rooms are `customer:{userId}`, `vendor:{vendorId}`,
  `booking:{bookingId}`, and `admins`. Booking-room membership is checked
  against the booking's customer/vendor; there is no `driver:{id}` room.
- Client-to-server handlers are `vendor:join`, `booking:join`, and
  `booking:leave`. Server emits `connected` with role/vendor context.
- Current event families include `booking.updated`,
  `booking.vendor_accepted`, `booking.delivered`,
  `booking.location.updated`, `vendor.order.created`, `.taken`, `.declined`,
  and `multi_service.*`.
- The existing handlers do not expose action acknowledgements, a common
  `eventId`/server-timestamp envelope, or an app-level reconnect resync call.
  REST endpoints can supply current orders/tracking state for a future resync.

**Push**

- `POST /devices/register` stores a OneSignal subscription token, platform, and
  app version. `DELETE /devices/register` deactivates that token. This is push
  token registration, not a device-ID/session binding.
- `sendPushNotification` sends through the OneSignal REST API. Vendor order
  creation, multi-service offers, and customer notification events currently
  trigger push. Booking status updates also use the existing
  email/SMS/WhatsApp providers. No app-specific FCM registration contract,
  custom looping alert sound, or shared socket/push `eventId` deduplication
  contract was found.
- The design's notification sounds and settings are client work, subject to
  agreeing the push payload/channel behavior.
- Independent drivers currently rely on dashboard refresh plus foreground
  location polling; there is no driver offer fanout or background location
  service.

## Gaps and proposed additions

Remaining proposals require implementation and verification. Effort is a
coarse estimate; risk refers to compatibility/security impact.

| Gap / finding | Proposed addition or modification | Effort | Risk |
|---|---|---:|---:|
| Independent-driver registration, role checks, approval, and trip endpoints are implemented by `20261210_add_driver_role.sql`, `20261211_add_independent_driver_workflows.sql`, and additive backend routes. The migrations are not applied or database-integration-tested. | Apply and verify migrations on a disposable database before deployment; test registration/review, concurrent acceptance, transition constraints, and delivery-code rejection/expiry. No production database was modified. | L | High |
| `profiles.role` is a single enum value, so one account cannot hold customer and partner roles simultaneously. | If multi-role is approved, model role memberships and migrate guards/session responses without breaking existing role checks. | M-L | High |
| Phone OTP is six digits. Partner OTP verification confirms a challenge but does not create an authenticated session. | Define role-specific OTP login/onboarding and align OTP lengths with the approved designs; preserve rate limiting and enumeration protections. | M | High |
| MPIN endpoint accepts 4–6 digits and stores `HMAC-SHA256(OTP_HMAC_SECRET, userId + PIN)` in `user_mpin_credentials`. No verification endpoint, trivial-PIN rejection, device binding, lockout, or local biometric/session unlock exists. | User selected server/device-bound verification. Replace the current setter/hash flow with a device-bound verifier using a salted slow hash, server-enforced attempts/lockouts, recovery through full login, and device-scoped session revocation. Keep biometric success limited to unlocking the device-bound refresh token. | M-L | High |
| Refresh sessions are Supabase sessions, not app-owned per-device sessions. `/auth/logout` globally signs out the user; device APIs only revoke push tokens. | Define per-install device registration, refresh/revocation behavior, and whether logout is local-device or account-wide before implementing app account switching. | M | High |
| Legacy booking transitions cover `pending_vendor`, `vendor_assigned`, `accepted`, `en_route`, `arrived`, `delivered`, and `cancelled`; they do not represent all requested trip stages. | Agree the canonical state machine and role actions, then add atomic transitions and client-label mapping. | M-L | High |
| Independent drivers see eligible legacy bookings for 15 seconds and the database acceptance RPC locks the booking row. Legacy vendor offers remain a separate flow. | Test first-valid-accept behavior against a local database, including vendor/driver races and stale offers; extend to server-side offer fanout and expiry events. | L | High |
| Authenticated driver location and trip-stage actions exist. Driver location updates are emitted to an active booking room; there is no driver Socket.IO room, persistent presence/heartbeat, or background tracking. | Add driver-scoped realtime offer delivery and background location after mobile permission, battery, and lifecycle behavior is implemented and tested. | L | High |
| Current realtime payloads lack a shared event identity and acknowledgements; existing rooms/events differ from the proposal. | Version event envelopes; add `eventId`, server timestamp, accept/reject acknowledgements, role-scoped rooms, dedupe, and reconnect resync. Keep existing event names during a compatibility period. | M-L | High |
| OneSignal pushes are sent without the proposed event-ID dedupe or custom per-role sound configuration. | Define one event contract for Socket.IO and OneSignal; add background/terminated routing and platform sound/channel metadata as appropriate. | M | Medium-high |
| Delivery OTP issue/verification currently uses six digits; issuance returns the code, and vendor verification allows five failed attempts. Multi-service fulfilments use a separate five-attempt lock. | Confirm intended OTP length and role model; unify secure issuance, masked display/resend, ownership, expiry, attempt lockout, and audit behavior. | M | High |
| Document-expiry sweep currently only logs that notifications are a TODO. | Implement expiry alerts and notification delivery once partner/vendor document rules are approved. | S-M | Medium |
| Coupon validation and quote endpoints exist, but UI-specific coupon eligibility/caps and priority-booking rules need contract verification. | Document authoritative quote inputs/outputs and add any missing eligibility/cap/priority rules after product decisions. | M | Medium-high |
| No endpoint was found for masked customer-driver calls or the proposed `urbantanker.in/d/{orderId}` driver link. | Add masked-call support and a short-lived, role- and order-scoped assignment link/token rather than trusting an order ID from a deep link. | M-L | High |
| No Google Maps key configuration is provided by this API. | Keep map keys in mobile flavor configuration as requested; no backend change unless remote map config is explicitly desired. | S | Low |
| Existing CI runs web/backend checks and builds, not Flutter flavors or mobile distribution. | Add the approved Flutter format/analyze/test/build and distribution workflows in the mobile repository. | M | Medium |

## Decisions needed before implementation

The following directions were supplied after the initial analysis:

- Add a new workflow for an independent driver; retain a single role per
  account.
- Offer orders to vendors and independent drivers in parallel; the first valid
  acceptance wins. Keep vendor-owned driver assignment as a separate workflow.
- Mask customer-driver calls.
- Generate replaceable sound placeholders.
- Use server/device-bound MPIN verification.
- Re-lock after 10 minutes in the background.
- Use custom CI/distribution targets (the target details are still needed).
- Proceed with the remaining implementation phases without waiting for
  additional approval.

The independent-driver request is treated as a standalone driver account
separate from vendor-owned drivers. Server-side acceptance is atomic for driver
requests; vendor/driver race behavior still needs database-backed verification.
Driver requests use the 15-second window. Custom CI and distribution targets
remain deferred.

## Migration and deployment status

The independent-driver backend additions are source-only until the two
numbered migrations are applied. They have not been run against a database or
validated against a disposable Postgres/Supabase instance. Do not run the
canonical `001_initial.sql` reset against an existing database. The backend
worktree had pre-existing modifications and staged audit-file deletions; those
were preserved. Driver push fanout, background location, and database-backed
concurrency/OTP tests remain incomplete.

Current code checks: backend TypeScript lint passes; 549 backend tests pass
when excluding two configuration tests affected by the environment's loaded
`.env.local` values. Those two tests fail in the unfiltered suite due to
configuration values differing from their expected isolated defaults.
