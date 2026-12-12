# ADR-0002: Flutter and Dart for the application

- **Status:** Accepted (provisional), 2026-12-12
- **Date:** 2026-12-12
- **Open decision:** PN-TBD-002 (final Flutter suitability)
- **Requirements:** PN-PLT-001…008, PN-GEN-010, PN-EDT-005, PN-EDT-006,
  PN-EDT-015, PN-EDT-016, PN-PER-001, PN-PER-002, PN-PER-012, PN-PER-013

## Context

The app must run on Android, iOS, Windows and Linux from one data model
(PN-PLT-001…004, PN-PLT-006). The architecture should also support the
future DIY Linux tablet with a colour display and stylus (PN-PLT-005). It
needs a capable canvas with pan, zoom and pressure-sensitive stylus input
(PN-EDT-005, PN-EDT-006, PN-EDT-015), and it has tight proposed memory
targets: about 40–80 MB idle and 80–150 MB for ordinary journaling
(PN-PER-012). The register already proposes Flutter, but leaves its final
suitability open until benchmarked on Windows and Android.

## Decision

- Use **Flutter** for the UI on every platform, and **Dart** for all
  application code, including the pure domain core.
- Keep everything that isn't UI in plain Dart packages, so that the core
  doesn't depend on Flutter (ADR-0006). If Flutter fails validation, only
  the UI layer has to be replaced.
- Use pointer events for stylus input, which carry pressure, tilt and device
  kind where the platform reports them (PN-EDT-012, PN-EDT-015).
- Build for Windows, Android and Linux from P1. **iOS is left out until the
  owner has a Mac to build it on.** PN-PLT-002 still applies: iOS is
  postponed, not dropped.

## Consequences

- One UI codebase for all four platforms, and a single language from the UI
  down to the domain core.
- The canvas, handwriting and page rendering are drawn directly, which gives
  control over visible-region rendering (PN-EDT-016, PN-PER-008).
- **Main risk: memory.** The Flutter engine has a baseline memory cost of its
  own. Whether ordinary journaling stays near the proposed targets has to be
  measured, not assumed.
- **Second risk: rich-text editing.** Flutter's rich-text editor packages
  vary in maturity. Because content is stored in our own format
  (ADR-0005), the editor can be swapped later without migrating data.
- Linux desktop builds are less widely used than mobile builds, so they need
  testing early, not just before release.

## Validation

The owner accepted Flutter **provisionally** on 2026-12-12, before any
benchmark. The register asks for benchmarks on Windows and Android. **This ADR
adds the DIY tablet's Linux board** to that list, because it is the device
most likely to run short of memory and graphics power (PN-PLT-005,
PN-PER-002).

The P1 app is the benchmark. It replaces the throwaway prototype that this
ADR first proposed, so the measurements describe the real app.

| What to measure | Windows PC and the owner's Android phone | DIY tablet's Linux board |
|---|---|---|
| Idle memory after start-up (PN-PER-012) | End of P1 | When the board exists |
| Memory while scrolling about 1,000 entries and editing plain text (PN-PER-012) | End of P1 | When the board exists |
| Cold start time | End of P1 | When the board exists |
| Scrolling smoothness | End of P1 | When the board exists |
| Rich-text editing (PN-PER-013) | When the editor exists (P3/P4) | When both exist |
| Canvas with about 500 pressure strokes: latency and smoothness | P4, on devices with a stylus | When both exist |

Basic journaling on a 2 GB RAM device (PN-PER-002) is checked when a suitable
device is available.

P1 has no rich text or canvas, so the end of P1 can't settle those two rows.
The status stays provisional until every row is measured. Results are
recorded in this ADR.

### Conditions for rejecting Flutter

These are decision thresholds for this ADR, not product requirements. They
apply to release builds, after a reasonable attempt to fix the problem.
Flutter is rejected if any of these holds:

1. Ordinary journaling with 1,000 entries uses more than 300 MB on Windows or
   the phone. That is twice the top of the PN-PER-012 target. A result
   between 150 and 300 MB is recorded as a missed target for the owner to
   decide on.
2. Memory keeps growing while entries are repeatedly scrolled and opened.
3. Cold start takes more than 5 seconds on the phone or the tablet board.
4. More than 5% of frames miss the display's refresh deadline while scrolling
   1,000 entries.
5. The app can't run on the tablet board, or basic journaling is unusable on
   a 2 GB RAM device.
6. Stylus pressure isn't available on the tablet, or strokes lag the stylus
   by more than about 50 ms.

If Flutter is rejected, a new ADR chooses the replacement. Only the UI layer
is replaced (ADR-0006).

## Alternatives considered

- **Qt / QML (C++):** strong on embedded Linux and the tablet, with good
  stylus support. Covers all four platforms, but the work is harder in C++
  and licensing needs care. It is the main fallback if Flutter fails on
  memory.
- **Kotlin Multiplatform with Compose Multiplatform:** good on Android.
  Desktop runs on the JVM, which works against the memory targets on Linux.
- **Web technologies (Tauri, Electron, Capacitor):** fast to build UI, but a
  WebView or browser engine costs memory and adds stylus latency. Electron
  in particular conflicts with PN-PER-012.
- **React Native:** no first-class Linux desktop support.
