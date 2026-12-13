# Project status

Where the project stands and what comes next. Every coding session reads this
first (`CLAUDE.md` imports it) and updates it before the session ends, so
the next session, in any tool, can pick up without the previous chat.

The project was set up in a claude.ai chat that can't be moved into VS Code.
Everything that chat decided is recorded here and in `docs/`.

_Last updated: 2026-12-13_

## Current phase

- **P0 (requirements, architecture, threat model, repository): done.** Merged
  in PR #1.
- **P1 (application shell and dashboard): in progress** on branch
  `p1-app-shell`. The owner approved the plan below.
- **ADR-0002 (Flutter) is Accepted (provisional).** The other ADRs are still
  **Proposed**. P1 builds on 0001, 0004 and 0006, so it is a prototype and
  must not be released until the owner accepts them.

## P1 plan

`docs/roadmap.md` has the agreed order of all the phases.

P1 is a Flutter app in `apps/notebook` for Windows, Android and Linux. Data
stays in memory; saving is P2. After each step, run the app on Windows, let
the owner try it, and commit.

- [x] 1. Record the Flutter decision (ADR-0002, workbook, mirror).
- [x] 2. Empty app that opens, added to the pub workspace.
- [x] 3. CI on Flutter: build Windows, an Android APK and Linux on every push,
      and attach the Windows and Android builds as downloads.
- [x] 4. Notebooks and entries in `notebook_core`, with repository interfaces.
- [x] 5. Navigation, theme, the "not saved yet" notice and the in-memory store.
- [x] 6. Dashboard: create, rename, pin, archive and restore notebooks.
- [x] 7. Journal: several entries per day, editor, filter by notebook.
- [x] 8. Quick capture button and Ctrl+N. The Journal tab lists only entries in
      no notebook, unless "All entries" is on.
- [x] 8b. Tools beside the page: date, notebook, mood and tags on the left, word
      count on the right. Narrow windows open them from a button.
- [x] 8c. Review points: quick captures look like yellow notes named "PostIt #1"
      and so on until they get a title; moods are emojis; a free-text "Up to"
      line (PN-UI-016, PN-JRN-015).
- [ ] 9. Benchmark on Windows and the phone; update the register's traceability.
- [ ] 10. **On hold.** Proof of concept: highlight text in an entry and link it to a notebook
      or another entry. Requested by the owner on 2026-12-13. See the open item
      below before building it.

Owner's choices for P1:

- Quick capture saves a journal entry dated today, in no notebook.
- The app is called **MindScribe** (capital M and S, no space). It was
  "Personal Notebook" until 2026-12-13. The workbook's file name, the `PN-`
  IDs and the package names keep the old wording.
- The app ID is `dev.scrapbookjournal.notebook`.
- The app follows the device's light or dark setting.
- Agents make the commits. The owner merges the pull requests. Before asking
  for approval, show the test results, open the app on Windows and say what
  changed. The owner's review points go into later commits.

## Next step

Steps 7, 8 and 8b are in pull request #4, waiting for the owner to merge. Their
review points are step 8c, which is committed after that pull request. Don't
push it until #4 is merged, or it will join #4. Then step 9.

Finding entries by tag can wait; the owner is in no hurry for it.

After P1, hold the planning session in `docs/roadmap.md` before starting P2.

Every page shares one `AppData`, which holds the repositories. Save through it
so that all open pages refresh. `EntryDraft` holds an entry while it is being
written, and the page and its side tools share it. New tools for the writing
page go in `entry_tools.dart`.

P2 stores the five mood names (Great, Good, Okay, Low, Rough), so change them
before then or not at all.

From step 5 on, the owner wants "vibe coding": they describe what they want
and try the result, and the agent writes the code. Don't set coding exercises.

## Development environment

- Windows 11 PC, with VS Code and its Dart, Flutter and Claude Code
  extensions. The Claude Code CLI is also installed.
- Flutter stable 3.50 (Dart 3.14).
- **Windows builds:** Build Tools for Visual Studio with the "Desktop
  development with C++" workload, which includes the Windows SDK. The full
  Visual Studio IDE is deliberately not installed.
- **Android builds:** Android Studio supplies the SDK, cmdline-tools and
  licences. Testing happens on the owner's Android phone over USB; there is
  no emulator. On this PC, Flutter can't install the NDK by itself, because
  `sdkmanager.bat` splits `ndk;<version>` at the semicolon. If a Flutter
  upgrade needs a new NDK, run `android.exe sdk install "ndk/<version>"` from
  the SDK's `cmdline-tools/latest/bin` folder.
- Claude's cloud workspace (the claude.ai chat) can't download the Flutter or
  Dart SDK. All building and running happens on the owner's PC and in CI.

## Hardware and platform notes

- The DIY Kindle has a **colour** screen. It is the "future custom Linux
  tablet" of PN-PLT-005. E-ink optimisation is out of scope (PN-PLT-009).
- A custom phone OS was mentioned as a possible future target. It is **not**
  in the register, so add it there before designing for it (PN-DEV-013).

## Open items for the owner

- **On hold at the owner's request (2026-12-13): don't raise it until they
  do.** Decide how links from highlighted text should work (P1 step 10). The
  register covers linking whole entries (PN-JRN-007) and tagging items and
  content blocks (PN-DAT-011), but not linking a range of text inside a
  block. Add a requirement before it becomes more than a proof of concept
  (PN-DEV-013). Questions: is it a link, a tag, or both? Does the target show
  what points to it? What happens when the highlighted text is edited or the
  target is archived?
- Choose a licence. The repository is public and has none, which means
  "all rights reserved".
- Decide on the questions in section 7 of `docs/security/threat-model.md`.
  They are not requirements until they are added to the register.
