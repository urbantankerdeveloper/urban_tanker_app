# ADR 0003: Device-bound MPIN verification

- Status: Accepted for Phase 5 design
- Decision: MPIN verification must be server/device-bound; it must not be
  implemented as a local-only hash check.

The backend analysis found that the current API has no MPIN verification,
device binding, or requested lockout flow. No MPIN storage or unlock flow is
implemented in Phase 1. The backend contract and device-bound session design
must be approved and delivered before the app enables MPIN or biometric unlock.
