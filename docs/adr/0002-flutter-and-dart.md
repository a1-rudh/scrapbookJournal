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
- Draw with Flutter's older engine, **Skia**, on Windows. The default engine,
  Impeller, failed the benchmark below. Android keeps the default.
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
- Skia on Windows is now the non-default choice, so a later Flutter release may
  remove it. Run the benchmark with both engines after each Flutter upgrade.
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

### Results at the end of P1 (2026-12-13)

Release builds made with Flutter 3.50.0, running
`apps/notebook/benchmark/journaling.dart` with 1,000 made-up entries. Each of 8
rounds swipes from the newest entry to the oldest, then opens 10 entries and
edits half of them.

- **PC:** HP Pavilion Gaming 15 (i5-10300H, 16 GB RAM), Windows 11, 144 Hz.
- **Phone:** Pixel 6a (6 GB RAM), Android 17, 60 Hz.

| | Limit | PC, Skia (chosen) | PC, Impeller | Phone |
|---|---|---|---|---|
| Start-up | 5 s (phone) | 0.2–0.4 s | 0.9–1.7 s | 0.2–0.5 s |
| Late frames, scrolling | 5% | 0.06–0.84% | **35–61%** | 0.04–0.13% |
| Late frames, opening and editing | none set | 0.4–4.2% | 6–36% | 3.7–5.1% |
| Idle memory, normal app | target 40–80 MB | 86 MB | 151 MB | 140 MB |
| Memory after each round | 300 MB, target 80–150 MB | 180–252 MB | **300–426 MB** | 227–241 MB |
| Memory after the last round, at rest | 300 MB, target 80–150 MB | 168 MB | 189 MB | 224 MB |
| Memory keeps growing | no | no | no | no |

How to read these numbers:

- PC memory is the working set, which includes files Windows can share or drop.
  The part only the app uses was 123 MB at rest after journaling. Phone memory
  is PSS, except after each round, where it is resident memory.
- Start-up on the PC was measured with the app's files already in Windows'
  file cache. The first start after a reboot is slower.
- On the PC with Skia, memory peaked at 322 MB for a moment. A video was also
  playing in a browser during most of that run.
- Phone figures after each round and while editing are from rounds 4–8. The
  phone had already dropped the earlier log lines.
- Impeller was slow even on a bare list without our cards (10% late, against
  0.1% with Skia), so the cause is the engine and not our screens.

**Against the conditions for rejecting Flutter:** none is met. Conditions 5 and
6 can't be checked yet, nor can the tablet part of condition 3.

**Missed targets, for the owner to decide on:** idle memory, and memory while
journaling, are above the PN-PER-012 targets on both devices.

**Known problem:** jumping from the oldest entry straight to the newest freezes
the list for 0.4–0.6 seconds, because it lays out every entry in between.
Dragging the scroll bar a long way may do the same. Look at this in P2, when
lists start reading from the database. _Fixed in P2 step 6; see below._

### Results at the end of P2 (2026-12-26)

The same benchmark and devices, now with the entries in the encrypted database
(ADR-0003) in a folder of its own. Each round also types a word every 300 ms
for 7 seconds, so the entry saves itself while every entry is loaded in the
list behind it, then jumps back to the newest entry. Skia on the PC, as chosen.

| | Limit | PC before fixes | PC after | Phone before fixes | Phone after |
|---|---|---|---|---|---|
| Adding 1,000 entries to the database | none set | 3.0 s | 2.1 s | — | 1.3 s |
| Late frames, scrolling | 5% | 0–0.8% | 0–0.2% | 0.2–3.8% | 0.1–0.8% |
| Late frames, opening and editing | none set | 0.2–2.3% | 0.2–3.1% | 4.5–5.1% | 4.2–6.5% |
| Late frames, typing | none set | 0–6% | 0.8–2.5% | 18–24% | 10–35% |
| Longest frame, jumping to the newest | none set | **0.75–1.12 s** | 4–8 ms | **0.86–0.92 s** | 8–84 ms |
| Idle memory | target 40–80 MB | 108 MB | 102 MB | PSS 170 MB | PSS 153 MB |
| Memory after each round | 300 MB, target 80–150 MB | 172–191 MB | 120–161 MB | RSS 267–315 MB | RSS 155–221 MB |
| Memory after the last round, at rest | 300 MB, target 80–150 MB | — | 107 MB | — | PSS 176 MB |
| Memory keeps growing | no | no | no | no | no |

How to read these numbers:

- "Before fixes" ran on the code of P2 step 5. The PC run stopped after 4
  rounds and the phone run after 7, when the benchmark lost a tap; it now taps
  again. The PC window was partly hidden during that run, so its drawing times
  are too low. Phone memory after each round is RSS, read inside the app.
- PC rounds 2 and 3 after the fixes overlap with the test suite running on the
  same PC, which explains their slightly higher late frames.
- The phone typing figures after the fixes come from two runs, one of them
  with only 4 rounds.

**Fixes made in this step:**

1. The journal list (`QuickTopSliverList`) starts again from the first entry
   when the top comes into view, instead of measuring every entry on the way.
   This removed the freeze.
2. A page of entries reads its tags in one query instead of one per entry.
3. A list that can't be seen (behind an entry being written, or on a hidden
   tab) waits to refresh until it can be seen (PN-PER-004).

**Against the conditions for rejecting Flutter:** none is met.

**Missed targets, for the owner to decide on:** memory is still above the
PN-PER-012 targets: idle on both devices, and while journaling on the phone.
After journaling it is lower than at the end of P1 (PC 107 MB, was 168 MB;
phone 176 MB, was 224 MB). Idle memory is a little higher (PC 102 MB, was
86 MB; phone 153 MB, was 140 MB), probably because the database is now open.

**Known problems:**

- **Typing in a long entry on the phone:** about 1 frame in 4 is late while
  typing in a 200-word entry, with frames of 40–65 ms. Fixes 2 and 3 did not
  change it, so the cost is in the writing box itself, which rebuilds and lays
  out the whole text for each change. The writing box is rebuilt as blocks in
  P3; measure again then. The PC is not affected.
- **Dragging the scroll bar a long way** on the PC still measures the entries
  in between, but spread over the frames of the drag, so it doesn't freeze.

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
