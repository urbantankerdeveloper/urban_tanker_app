# ADR 0001: Riverpod for application state

- Status: Accepted
- Decision: Use `flutter_riverpod` for dependency injection and feature state.

Riverpod keeps repositories and controllers independently testable, supports
the feature-first structure, and avoids widget-owned networking. The Phase 1
authentication controller uses a mock repository behind a domain interface;
backend integration remains deferred.
