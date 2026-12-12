# Project status

Where the project stands and what comes next. Every coding session reads this
first (`CLAUDE.md` imports it) and updates it before the session ends, so
the next session, in any tool, can pick up without the previous chat.

The project was set up in a claude.ai chat that can't be moved into VS Code.
Everything that chat decided is recorded here and in `docs/`.

_Last updated: 2026-12-12_

## Current phase

- **P0 (requirements, architecture, threat model, repository): done.** Merged
  in PR #1. All ADRs are still **Proposed**.
- **P1 (application shell and dashboard): not started.** It is waiting only
  on the Flutter decision below.

## Next step

1. **The owner decides ADR-0002 (PN-TBD-002).** Proposal: accept Flutter
   **provisionally**, and use the real P1 app as the benchmark instead of a
   throwaway prototype. Measure on Windows and the owner's Android phone at
   the end of P1, and on the DIY tablet's Linux board once it exists. Leave
   iOS out until a Mac is available to build it.
2. **If accepted, work on branch `p1-app-shell`:**
   - Update ADR-0002 to "Accepted (provisional)" and add the conditions that
     would make us reject Flutter. Record the resolution in the workbook's
     Open Decisions sheet and regenerate the mirror (ADR-0001).
   - Plan P1 and explain the plan to the owner before writing code. P1 is a
     Flutter app in `apps/notebook` for Windows, Android and Linux, with:
     - a dashboard of notebook cards (create, rename, pin, archive)
     - a quick-capture button
     - a simple journal screen that allows several entries per day

     Data stays in memory for now; saving is P2.
   - Add the app to the pub workspace. Switch CI to Flutter: build for
     Windows, Android (APK) and Linux on every push, and attach the Windows
     and Android builds as downloadable artifacts.
   - Work in small steps. Run the app on Windows after each one, and commit
     at each checkpoint.

## Development environment

- Windows 11 PC, with VS Code and its Dart, Flutter and Claude Code
  extensions. The Claude Code CLI is also installed.
- Flutter stable 3.50 (Dart 3.14).
- **Windows builds:** Build Tools for Visual Studio with the "Desktop
  development with C++" workload, which includes the Windows SDK. The full
  Visual Studio IDE is deliberately not installed.
- **Android builds:** Android Studio supplies the SDK, cmdline-tools and
  licences. Testing happens on the owner's Android phone over USB; there is
  no emulator.
- Claude's cloud workspace (the claude.ai chat) can't download the Flutter or
  Dart SDK. All building and running happens on the owner's PC and in CI.

## Hardware and platform notes

- The DIY Kindle has a **colour** screen. It is the "future custom Linux
  tablet" of PN-PLT-005. E-ink optimisation is out of scope (PN-PLT-009).
- A custom phone OS was mentioned as a possible future target. It is **not**
  in the register, so add it there before designing for it (PN-DEV-013).

## Open items for the owner

- Confirm that `flutter doctor` shows Visual Studio (Build Tools) as green,
  and that `flutter devices` lists the phone.
- Remove the duplicate local clone that was still on `p0-foundation`.
- Choose a licence. The repository is public and has none, which means
  "all rights reserved".
- Decide on the questions in section 7 of `docs/security/threat-model.md`.
  They are not requirements until they are added to the register.
