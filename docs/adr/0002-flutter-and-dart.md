# ADR-0002: Flutter and Dart for the application

- **Status:** Proposed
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

## Validation before acceptance

The register asks for benchmarks on Windows and Android. **This ADR adds the
DIY tablet's Linux board** to that list, because it is the device most likely
to run short of memory and graphics power (PN-PLT-005, PN-PER-002).

Build a throwaway prototype with a journal list of about 1,000 entries, a
rich-text page and a canvas with about 500 pressure strokes. On each target,
measure:

1. Idle memory (RSS) after start-up, against PN-PER-012.
2. Memory while scrolling the list and editing text, against PN-PER-012 and
   PN-PER-013.
3. Cold start time.
4. Stylus latency and stroke smoothness on the canvas.
5. Whether the app runs at all on a 2 GB RAM device (PN-PER-002).

Record the results in this ADR and accept it, or reject it and choose an
alternative, before P1 starts.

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
