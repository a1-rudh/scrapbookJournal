# ADR-0006: Repository and package layout

- **Status:** Accepted, 2026-12-13
- **Date:** 2026-12-12
- **Requirements:** PN-PLT-006, PN-PLT-007, PN-EDT-017, PN-PER-003,
  PN-PER-011, PN-DEV-001, PN-DEV-002, PN-DEV-005, PN-DEV-006, PN-DEV-008,
  PN-DEV-009, PN-DEV-015

## Context

One data model must serve four platforms plus the DIY tablet (PN-PLT-006).
Platform-specific code must sit behind abstractions (PN-PLT-007). Heavy
optional features must not stay loaded in the core process (PN-PER-011).
Builds must be reproducible (PN-DEV-015). The code is hosted on GitHub and
developed in VS Code on Windows (PN-DEV-002, PN-DEV-003).

## Decision

- **One Git repository**, organised as a Dart **pub workspace**. The root
  `pubspec.yaml` lists every package, and a single `dart pub get` resolves
  them together with one shared lock file.
- **Layout:**

  ```
  apps/notebook/              Flutter application (P1)
  packages/notebook_core/     Domain model and rules, pure Dart (P0+)
  packages/notebook_storage/  SQLite + SQLCipher, migrations, FTS,
                              attachment files (P2)
  packages/notebook_crypto/   Key hierarchy and encryption, wrapping
                              established libraries (P6)
  packages/notebook_sync/     Change journal replication (P8)
  docs/                       Requirements, architecture, ADRs,
                              threat model
  tools/                      Repository tooling
  ```

  Packages are created in the phase that needs them, not before.
- **Dependency direction:** `apps → services → (storage, crypto, sync) →
  core`. `notebook_core` depends only on the Dart SDK: no Flutter, no
  `dart:io`, no database. This keeps the core fast to test and portable to
  any platform or embedder.
- **Platform abstractions** are Dart interfaces defined next to the code that
  uses them, with one implementation per platform in the app or in a small
  platform package (PN-PLT-007).
- **Optional heavy modules** (local AI in P9, video rendering in P10) live in
  their own packages and run in separate isolates or processes, loaded only
  when used (PN-PER-003, PN-PER-011).
- **Reproducible builds:** the SDK constraint is pinned in each
  `pubspec.yaml`, and the workspace `pubspec.lock` is committed once it
  exists (PN-DEV-015).
- **Dependencies** are listed with a reason in `docs/dependencies.md`, and a
  new one is added only with a reason (PN-DEV-008).
- **Line endings** are normalised to LF by `.gitattributes`, so formatting
  checks behave the same on Windows and in CI.
- **CI** (GitHub Actions) runs `dart format`, `dart analyze --fatal-infos`
  and the tests on every push and pull request. It also checks that the
  requirements Markdown mirror matches the workbook. Flutter builds for each
  platform join CI in P1.

## Consequences

- Cross-package changes are one commit and one review.
- The pure-Dart core can be tested without a device, an emulator or Flutter.
- Keeping core free of `dart:io` takes discipline. The `AGENTS.md` rules and
  code review enforce it. An import check in CI can be added if it becomes a
  problem.

## Alternatives considered

- **Separate repositories per package:** more overhead for a single-developer
  project, and versions drift between them.
- **One big Flutter package:** fastest to start, but the domain logic gets
  tangled with UI and platform code, and the tablet or a future headless
  sync tool couldn't reuse it.
