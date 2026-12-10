# Urban Tanker design tokens — approved

**Status: approved for use by the user.**

At review, you directed that the Flutter app use the colors from `ut_landing`
rather than the PDF-derived colors. This intentionally changes the original
PDF-pixel-sampling requirement: the table below is copied from the active
React application's `src/theme/colors.scss`, not sampled from the design PDFs.
It preserves the source values without guessing. The user approved this
palette for the Flutter theme.

The legacy `public_html/platform.css` defines a second palette. It is not used
here because `src/theme/colors.scss` is the active application's theme source.

## Color palette from the active `ut_landing` theme

| Token | Hex | Current source value | Proposed app role |
|---|---|---|---|
| Ink | `#10343A` | `$ink` | Primary dark text / dark teal |
| Muted | `#567073` | `$muted` | Secondary text |
| Line | `#DCE9E8` | `$line` | Borders and separators |
| Paper | `#F5FBFC` | `$paper` | Page background |
| White | `#FFFFFF` | `$white` | Main surface |
| Aqua | `#007C91` | `$aqua` | Primary brand accent |
| Aqua dark | `#005C6C` | `$aqua-dark` | Darker brand accent |
| Teal 50 | `#E8F6F8` | `$teal-50` | Pale teal surface |
| Teal 100 | `#CDEBF0` | `$teal-100` | Light teal surface |
| Teal 200 | `#9ADBE5` | `$teal-200` | Teal highlight |
| Teal 400 | `#2AA3B7` | `$teal-400` | Mid-tone teal accent |
| Teal 700 | `#006475` | `$teal-700` | Dark teal accent |
| Teal 900 | `#00434E` | `$teal-900` | Deep teal |
| Aqua light | `#E2F5F5` | `$aqua-light` | Light accent surface |
| Mint | `#C7EADB` | `$mint` | Approved success status |
| Yellow | `#F8CA63` | `$yellow` | Approved warning status |
| Coral | `#D96250` | `$coral` | Approved danger status |
| Coral strong | `#B8432F` | `$coral-strong` | Approved strong danger status |

The user approved this status mapping:

| Semantic role | Approved token |
|---|---|
| Success | Mint `#C7EADB` |
| Warning | Yellow `#F8CA63` |
| Danger | Coral `#D96250` / Coral strong `#B8432F` |
| Information | Aqua `#007C91` |

## Font families

Font names were read from embedded PDF font resources:

| Design | Embedded font evidence | Proposed family |
|---|---|---|
| Customer | `Manrope-ExtraLight` subsets; `Helvetica` and `Helvetica-Bold` fallbacks | Manrope, with PDF fallback usage verified per screen |
| Delivery partner | `Inter-Regular`; `IBMPlexMono-Medium` and `IBMPlexMono-SemiBold`; Helvetica fallbacks | Inter and IBM Plex Mono |
| Vendor | Inter and IBM Plex Mono subsets; some Liberation Sans and Helvetica fallback subsets | Inter and IBM Plex Mono, with fallback usage verified per screen |

The approved Urban Tanker logo and wordmark assets have been copied from
`ut_landing/public/` into `assets/brand/`. Matching font files are bundled
under `assets/fonts/`: Manrope and Inter variable TrueType files, plus IBM Plex
Mono Medium and SemiBold. These fonts are sourced from the official Google
Fonts repository under the SIL Open Font License; the corresponding license
texts are included alongside the font files. `ut_landing` supplies Manrope and
DM Mono through npm, but DM Mono is not the IBM Plex Mono used in the partner
designs.

## Remaining measurement

Spacing, radii, shadows, and per-screen font weights still require measurement
from the PDF pages before the relevant screens can be considered pixel-accurate.

## Approval

The `src/theme/colors.scss` palette and status mapping above are approved. This
approval replaces the original PDF-pixel color-sampling requirement. Page
spacing, radii, and shadows still require direct measurement from the design
PDFs.
