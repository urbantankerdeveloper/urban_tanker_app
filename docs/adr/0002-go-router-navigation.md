# ADR 0002: GoRouter for role-aware navigation

- Status: Accepted
- Decision: Use `go_router` for app routing and session redirects.

Authentication routes remain available while signed out. Once authenticated,
the router sends the session to its own role route and redirects attempts to
open a different role's route. Deep-link and notification destinations will be
added with the corresponding feature flows.
