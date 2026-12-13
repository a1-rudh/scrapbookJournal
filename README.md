# MindScribe (scrapbookJournal)

A private, offline-first personal notebook: journaling, scrapbooking, ideas,
goals, learning and project documentation in one place. It runs on Android,
iOS, Windows and Linux, and is designed to also run on a future DIY Linux
tablet with a colour display and stylus (PN-PLT-005).

Everything is private by default and works without any cloud service. Data is
encrypted on the device, sync is self-hosted and end-to-end encrypted, and the
optional AI assistant runs locally.

## Status

**Phase P1: application shell and dashboard, in progress.** The app is a
prototype: it opens, but doesn't save anything yet. `docs/status.md` has the
current plan, and `docs/adr/README.md` shows which decisions are accepted.

| Phase | Scope |
|---|---|
| P0 | Requirements, architecture, threat model and repository |
| P1 | Cross-platform application shell and dashboard |
| P2 | Identity, notebooks, collections and persistence |
| P3 | Journal, document pages and content engine |
| P4 | Rich text, attachments, canvas and handwriting |
| P5 | Goals, activities, ideas, learning, projects and people |
| P6 | Local security, encryption and recovery |
| P7 | Search, revision history and backup |
| P8 | Self-hosted encrypted synchronisation |
| P9 | Local AI assistant |
| P10 | Story Studio and private sharing |
| P11 | Git integration and other optional capabilities |
| P12 | Platform validation and performance optimisation |

## Where things are

| Path | What it is |
|---|---|
| `docs/requirements/Personal_Notebook_Requirements_Register_v1.0.xlsx` | **Master requirements register (PN-SRS-001).** Source of truth. |
| `docs/requirements/requirements.md` | Generated, read-only Markdown mirror of the register. |
| `docs/architecture/overview.md` | Architecture overview. |
| `docs/adr/` | Architecture decision records. |
| `docs/security/threat-model.md` | Threat model. |
| `docs/dependencies.md` | Every dependency and why it is needed. |
| `apps/notebook/` | The Flutter application. |
| `packages/notebook_core/` | Pure-Dart domain core (no Flutter, no I/O). |
| `packages/notebook_storage/` | The encrypted database. |
| `tools/` | Repository tooling. |
| `AGENTS.md` | Rules for coding agents and contributors. Read before changing anything. |

## Working on the code

Requirements: Flutter 3.50 (stable channel), which includes Dart 3.14.
Windows builds also need Build Tools for Visual Studio with the "Desktop
development with C++" workload.

To run the app on Windows:

```sh
cd apps/notebook
flutter run -d windows
```

To run the checks, start from the repository root. These work the same in PowerShell, Command
Prompt and bash:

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

`flutter pub get` resolves the whole workspace, `dart format` formats the
code, `dart analyze` runs static analysis, and `dart test` and `flutter test`
run the tests.

GitHub Actions runs the same checks on every push and pull request, on both
Linux and Windows (`.github/workflows/ci.yml`). It also builds the app for
Windows, Android and Linux. The Windows and Android builds can be downloaded
from the run's page for 14 days. They are unsigned test builds.

## Changing requirements

Edit the workbook, then regenerate the Markdown mirror:

```sh
pip install openpyxl
python tools/requirements_to_md.py docs/requirements/Personal_Notebook_Requirements_Register_v1.0.xlsx docs/requirements/requirements.md
```

Requirement IDs are permanent and are never renumbered or reused.
