# Rules for coding agents and contributors

These rules apply to every coding agent (Codex, Claude or any other) and to
human contributors. Most of them restate requirements from the register;
the requirement ID is given so the rule can be traced.

## Working with the owner

- Start every session by reading `docs/status.md`. It says where the project
  stands and what comes next. Update it before the session ends.
- The owner is learning Flutter and Dart through this project. Explain plans
  and code in plain terms. Wait for approval of a plan before writing code.
- Work in small steps. Run the app after each step so the owner can see it,
  and commit at each checkpoint.

## Before writing code

1. Read the requirements that apply to the change. The register is
   `docs/requirements/Personal_Notebook_Requirements_Register_v1.0.xlsx`;
   `docs/requirements/requirements.md` is a readable mirror. (PN-DEV-012)
2. Read `docs/architecture/overview.md`, the ADRs in `docs/adr/` that touch
   the area, and `docs/security/threat-model.md` for anything that handles
   user data, keys, files, logs, sync or sharing. (PN-DEV-012)
3. Check the Open Decisions sheet. If the work depends on a decision that is
   still TBD, resolve it first or stop and raise it. Proposed targets and TBD
   items are not frozen. (Register rule 5)

## Never

- Invent product requirements. When a detail is missing, stop and record it
  as an open question instead of guessing. (PN-DEV-013)
- Renumber, reuse or delete requirement IDs. (Register rule 2)
- Mark a requirement Verified without recorded test or acceptance evidence.
  (Register rule 4)
- Commit credentials, passwords, tokens or encryption keys, including test
  keys that look real. (PN-DEV-009)
- Write user content, keys, passwords, recovery phrases or decrypted data to
  logs, crash reports or debug output. (PN-SEC-020)
- Write custom cryptographic algorithms. Use established libraries through the
  `notebook_crypto` boundary. (PN-SEC-007, PN-SEC-008)
- Send personal content to any network service, including AI services, except
  through the designed sync and sharing paths. (PN-AI-002, PN-GEN-009)
- Add a dependency without a written justification. (PN-DEV-008)

## Always

- Keep `packages/notebook_core` pure Dart: no Flutter, no `dart:io`, no
  database code. Platform-specific code lives behind interfaces. (PN-PLT-007,
  PN-EDT-017)
- Give every independently addressable entity a permanent UUIDv4 `EntityId`.
  Moving keeps the ID; duplicating creates a new one. (PN-DAT-001,
  PN-DAT-026, PN-DAT-027)
- Add automated tests with every significant feature. Put the requirement IDs
  a test covers in its `group` or `test` name, e.g.
  `group('PN-DAT-001 permanent identity', ...)`. (PN-DEV-006)
- Record architectural decisions as ADRs in `docs/adr/`. (PN-DEV-007)
- Reflect requirement changes in the workbook, then regenerate the mirror.
  (PN-DEV-010)
- Keep requirement traceability when refactoring: update Source File(s) and
  Test File(s) in the register when files move. (PN-DEV-011)
- Commit at logical checkpoints. (PN-DEV-014)

## Commit messages

```
<area>: <imperative summary>

<why, if not obvious>

Refs: PN-XXX-NNN, PN-YYY-NNN
```

`<area>` is a package or folder, such as `core`, `storage`, `app`, `docs`
or `ci`.

## Layout

```
apps/notebook/            Flutter application
packages/notebook_core/   Domain model and rules, pure Dart
packages/notebook_storage Encrypted database on the device
packages/notebook_crypto  Key hierarchy and encryption, created in P6
docs/                     Requirements, architecture, ADRs, threat model
tools/                    Repository tooling
```

## Checks (run before pushing; CI runs the same)

```sh
flutter pub get
dart format .
dart analyze --fatal-infos
cd packages/notebook_core
dart test
cd ../notebook_storage
dart test
cd ../../apps/notebook
flutter test
cd ../..
```
