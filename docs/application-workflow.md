# Urban Tanker application workflow

This document describes the current application flow as implemented in the Flutter app.

## 1. High-level system

```mermaid
flowchart LR
    U[Users] --> A[Flutter app]
    A --> AUTH[Authentication and session]
    A --> API[REST API]
    A --> RT[Realtime Socket.IO]
    A --> MAP[Google Maps or OpenStreetMap]
    A --> PAY[Razorpay]
    A --> PUSH[Push notifications]
    API --> DB[(Application backend and database)]
    RT --> API
```

The app supports four account roles:

- Customer
- Vendor
- Delivery partner
- Admin

The active role determines the home screen and the routes available through `go_router`.

## 2. Application startup

```mermaid
flowchart TD
    START[App launch] --> SPLASH[Splash screen]
    SPLASH --> RESTORE[Restore saved session]
    RESTORE -->|Valid session| ROLE[Resolve active role]
    RESTORE -->|No tokens or 401/403| LOGIN[Authentication]
    RESTORE -->|Network error| RETRY[Splash retry state]
    RETRY --> RESTORE
    ROLE --> CUSTOMER[Customer home]
    ROLE --> VENDOR[Vendor dashboard]
    ROLE --> DRIVER[Driver dashboard]
    ROLE --> ADMIN[Admin workspace]
```

Startup behavior:

1. The native splash appears before Flutter draws.
2. The Flutter splash waits for auth restoration and has a short minimum display time.
3. Network restore failures stay on splash with Retry.
4. Missing/expired session data proceeds to authentication.
5. The selected role determines the first application home screen.

## 3. Authentication workflow

```mermaid
flowchart TD
    LAND[Landing or auth entry] --> METHOD[Choose login method]
    METHOD --> PASSWORD[Email or password]
    METHOD --> OTP[Mobile OTP]
    METHOD --> SIGNUP[Create account]

    PASSWORD --> AUTH[Authenticate]
    OTP --> REQUEST[Request OTP]
    REQUEST --> VERIFY[Verify 6-digit code]
    VERIFY --> AUTH

    SIGNUP --> SIGNUPOTP[Verify signup phone/email]
    SIGNUPOTP --> CREATE[Create account]
    CREATE --> AUTH

    AUTH --> SESSION[Create or restore session]
    SESSION --> ROLECOUNT{Roles available?}
    ROLECOUNT -->|One role| HOME[Go to role home]
    ROLECOUNT -->|Multiple roles| PICK[Role picker]
    PICK --> HOME

    SESSION --> MFA{Admin MFA required?}
    MFA -->|Yes| MFAFLOW[Admin MFA]
    MFAFLOW --> HOME
```

Authentication also supports:

- Role selection and adding additional roles.
- MPIN setup/unlock.
- Admin MFA.
- Profile and mobile-number changes.
- Sign-out clearing the active session.

## 4. Customer workflow

```mermaid
flowchart TD
    C0[Customer home] --> BOOK[Book tanker service]
    C0 --> BOOKINGS[My bookings]
    C0 --> PLANS[Membership plans]
    C0 --> ACCOUNT[Customer account]

    BOOK --> DETAILS[Choose service, date, time and quantity]
    DETAILS --> PHONE{Phone verified?}
    PHONE -->|No| PHONEOTP[Verify phone OTP]
    PHONE -->|Yes| CONFIRM[Confirm booking]
    PHONEOTP --> CONFIRM
    CONFIRM --> PAY[Payment]
    PAY --> TRACK[Delivery tracking]

    BOOKINGS --> TRACK
    TRACK --> STATUS[View live status and route]
    TRACK --> OTP[Delivery OTP]
    TRACK --> RATING[Rate completed delivery]
```

Customer routes:

- `/home/customer`
- `/customer/booking`
- `/customer/bookings`
- `/customer/tracking?id=<bookingId>`
- `/customer/payment?id=<bookingId>`
- `/customer/plans`
- `/customer/account`

## 5. Vendor workflow

```mermaid
flowchart TD
    V0[Vendor dashboard] --> FLEET[Fleet overview]
    V0 --> ORDERS[Orders]
    V0 --> VEHICLES[Vehicles]
    V0 --> DRIVERS[Drivers]

    FLEET --> ASSIGN[Assign available resources]
    ORDERS --> ACCEPT[Review order]
    ORDERS --> ASSIGN
    VEHICLES --> ADDV[Add or manage vehicle]
    DRIVERS --> ADDD[Add or manage driver]

    ASSIGN --> TRACKV[Monitor assigned order]
```

Vendor responsibilities:

- Review fleet and order status.
- Add/manage vehicles and drivers.
- Assign orders to available drivers.
- Monitor operational progress.

## 6. Delivery partner workflow

```mermaid
flowchart TD
    D0[Driver dashboard] --> REQUEST[Available request]
    D0 --> ASSIGNED[Assigned order]
    D0 --> ISSUE[Access issue]

    REQUEST --> DECISION{Accept?}
    DECISION -->|Accept| ASSIGNED
    DECISION -->|Reject| REASON[Select rejection reason]
    REASON --> REQUEST

    ASSIGNED --> ARRIVE[Arrive at customer]
    ARRIVE --> OTP[Enter/share delivery OTP]
    OTP --> TRIP[Trip controls]
    TRIP --> COMPLETE[Complete delivery]

    ASSIGNED --> ISSUE
    ISSUE --> UPDATE[Record access problem]
```

Driver routes:

- `/home/delivery-partner`
- `/driver/request/:id`
- `/driver/assigned/:id`
- `/driver/access-issue/:id`
- `/driver/trip/:id`

## 7. Admin workflow

```mermaid
flowchart TD
    A0[Admin workspace] --> DASH[Dashboard]
    A0 --> MAP[Live map]
    A0 --> BOOKINGS[Bookings]
    A0 --> PARTNERS[Partners]
    A0 --> USERS[Users and roles]
    A0 --> OPS[Operations]

    PARTNERS --> VENDOR[Vendor management]
    PARTNERS --> DRIVER[Driver management]
    PARTNERS --> VEHICLE[Vehicle management]

    OPS --> PAYMENTS[Payments]
    OPS --> PRICING[Pricing]
    OPS --> COUPONS[Coupons]
    OPS --> ALERTS[Alerts]
    OPS --> REPORTS[Reports]
    OPS --> AUDIT[Audit log]

    DASH --> DETAIL[Booking detail]
    BOOKINGS --> DETAIL
    DETAIL --> ASSIGN[Assign or update booking]
```

Admin access is permission-aware. `super_admin`, `operations`, and `finance` roles see different route groups through `canAccessAdminRoute`.

Admin routes include:

- `/admin/home`
- `/admin/live-map`
- `/admin/bookings`
- `/admin/bookings/:bookingId`
- `/admin/partners`
- `/admin/partners/:type/:id`
- `/admin/users`
- `/admin/payments`
- `/admin/pricing`
- `/admin/coupons`
- `/admin/alerts`
- `/admin/reports`
- `/admin/audit`
- `/admin/settings`

## 8. Shared application services

```mermaid
flowchart LR
    UI[Screen widgets] --> PROVIDERS[Riverpod providers]
    PROVIDERS --> REPOS[Feature repositories]
    REPOS --> API[REST API]
    UI --> REALTIME[RealtimeService]
    UI --> MAPS[AppMap]
    UI --> NOTIFY[Push notifications]
    MAPS --> GOOGLE[Google Maps]
    MAPS --> OSM[OpenStreetMap]
```

Shared responsibilities:

- Riverpod providers own auth, repository, dashboard, and async state.
- Feature repositories translate API responses and errors.
- `RealtimeService` centralizes Socket.IO event streams.
- `AppMap` abstracts Google Maps and OpenStreetMap.
- Push notifications identify the active user after login.
- `SessionTokenStore` caches access/refresh tokens and persists them securely.

## 9. Push notification end-to-end checks

The app-side notification path is:

1. Initialize OneSignal after the first Flutter frame.
2. Restore the active user ID and call `OneSignal.login(userId)`.
3. Request notification permission and register the current OneSignal
   subscription through `POST /devices/register`.
4. Observe subscription changes and deactivate replaced or removed
   subscriptions through `DELETE /devices/register`.
5. Route notification taps using the authenticated role and payload
   `bookingId`/`eventType`; backend `booking_id`/`event_type` keys are also
   accepted.
6. Preserve taps received before auth restoration and route them after the
   restored session becomes available.

The app-side routing tests cover customer tracking, driver offer, driver
assignment, role-home fallback, and snake_case payloads. Delivery verification
still requires real-device and backend/provider tests:

- Android: add the OneSignal/FCM `google-services.json` and Firebase credentials
  configured for the exact release package.
- iOS: configure OneSignal APNs credentials, a signing team/provisioning
  profile, and verify the release `aps-environment` entitlement.
- Backend: verify authenticated device registration/deactivation, role-scoped
  payloads, and OneSignal delivery for foreground, background, and terminated
  app states.
- Product contract: define whether notification taps are safe to replay after
  sign-out/sign-in, and add shared event IDs to deduplicate overlapping push
  and Socket.IO updates.

## 9. Main state transitions

```mermaid
stateDiagram-v2
    [*] --> Splash
    Splash --> Authenticated: valid session
    Splash --> Login: no session
    Splash --> Retry: restore network error
    Retry --> Splash
    Login --> Authenticated: login succeeds
    Authenticated --> Login: sign out
    Authenticated --> RolePicker: multiple roles
    RolePicker --> Authenticated: role selected
```

This workflow reflects the current router and feature structure. Backend permissions and API response details should be verified against the deployed API before using the document as a production operations runbook.
