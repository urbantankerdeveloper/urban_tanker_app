# UI redesign decisions

- `RICH_UI_ENABLED` is the single visual feature flag, exposed in code as
  `AuthFeatureFlags.richUi`. Its default remains enabled. `newUiEnabled` is a
  source-compatible alias so existing workflow and navigation gates do not
  change behavior. Existing build configurations that set
  `NEW_UI_ENABLED=false` continue to work when `RICH_UI_ENABLED` is unset.
- Rich UI uses the existing Urban Tanker teal palette, logo assets, and local
  Manrope font. No new package or third-party visual asset is introduced.
- Cards and navigation surfaces are solid and theme-aware. Backdrop blur is
  removed instead of adding it to a modal scrim, keeping scroll and transition
  rendering predictable on mid-range devices.
- Existing payment options, wallet APIs, and account data flows remain intact;
  this redesign adds no wallet balance or wallet screen.
- `RESTRICT_MAP_TO_CHENNAI` defaults to true to preserve the booking picker's
  existing service-area restriction. Setting it to false allows booking-map
  selections outside Chennai; registered-location selection remains
  unrestricted as before.
- Order details prefer vendor names, driver names, and vehicle registration
  numbers from existing API payloads and providers. If a label is unavailable,
  the UI uses a neutral assignment label instead of exposing an internal ID.
  Location text uses the saved address when available and a generic pinned-map
  label otherwise; no external reverse-geocoding service is introduced.
- The shared 16 dp card radius and theme-level spacing, typography, colors, and
  shadows are the source of truth for the dashboard surfaces.
