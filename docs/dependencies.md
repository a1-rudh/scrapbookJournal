# Dependencies

Every dependency is listed here with the reason it is needed (PN-DEV-008).
Add a row in the same change that adds the dependency. Prefer the Dart SDK,
then packages published by the Dart or Flutter teams, then well-maintained
community packages. Never add one just to save a few lines.

## Runtime

| Package | Used by | Why |
|---|---|---|
| — | — | `notebook_core` has no runtime dependencies. UUID generation uses `dart:math`'s `Random.secure()` instead of a UUID package, because the format is a few lines and the secure random source is the part that matters (ADR-0004). |
| `flutter` (SDK) | `apps/notebook` | The UI toolkit (ADR-0002). |
| `material_ui` | `apps/notebook` | The Flutter team's buttons, cards, dialogs and theming. Flutter 3.47 moved these out of the SDK and deprecated `package:flutter/material.dart` in favour of this package, so it replaces part of Flutter rather than adding something new. |

| `sqlite3` | `notebook_storage` | The database, with a ready-made SQLCipher build for every platform (ADR-0003). It checks each downloaded library against a known hash. The older `sqlcipher_flutter_libs` is discontinued. SQLCipher and OpenSSL have their own licences, so the app must show their notices before it is released. |
| `path` | `notebook_storage` | The Dart team's package for joining file paths. `sqlite3` already needs it. |
| `ffi` | `apps/notebook` | The Dart team's helpers for calling Windows, used to lock the key with the Data Protection API. `sqlite3` already needs it. |
| `fleather` | `apps/notebook` | The editor for formatted writing (ADR-0011). MIT licence. Writing our own would mean redoing cursors, selection, phone keyboards and undo. Its code makes no network calls and keeps no log. It brings six more packages: `parchment`, `parchment_delta`, `quiver`, `diff_match_patch`, `html` and `csslib`. |

Considered and not used:

- **`flutter_secure_storage`:** it can delete the stored key when a read fails,
  which would lose the user's notes (ADR-0007).
- **`path_provider`:** about 12 more packages, to look up one folder.
- **`file_selector`:** needs Developer Mode to build on Windows and can't save
  files on Android. The app opens the system's own file windows (ADR-0008).
- **`flutter_quill`, `appflowy_editor` and `super_editor`:** other editors. The
  reasons are in ADR-0011.

## Development only

| Package | Used by | Why |
|---|---|---|
| `lints` | `notebook_core`, `notebook_storage` | The Dart team's recommended lint set, used by `dart analyze`. |
| `flutter_lints` | `apps/notebook` | The Flutter team's lint set. It adds Flutter-specific checks to `lints`. |
| `flutter_test` (SDK) | `apps/notebook` | Flutter's test tools, for testing screens without a device (PN-DEV-006). |
| `test` | `notebook_core`, `notebook_storage` | The standard Dart test runner (PN-DEV-006). |

## Tooling and CI

| Tool | Where | Why |
|---|---|---|
| `openpyxl` 3.1.5 (Python) | `tools/requirements_to_md.py`, CI | Reads the requirements workbook to regenerate its Markdown mirror (PN-DEV-010). |
| `actions/checkout` | CI | Checks out the repository. |
| `subosito/flutter-action` | CI | Installs the pinned Flutter version, which includes Dart. The Flutter team doesn't publish its own action. This is the widely used community one, pinned to an exact commit so it can't change without review. |
| `unzip` (Chocolatey) | CI (Windows) | Unpacks Flutter. GitHub's Windows image no longer includes it, and `subosito/flutter-action` needs it ([issue 408](https://github.com/subosito/flutter-action/issues/408)). Remove when that is fixed. |
| `actions/setup-java` | CI | Installs Java, which the Android build needs. |
| `actions/upload-artifact` | CI | Attaches the Windows and Android builds to each run, so they can be downloaded. |
| `clang`, `cmake`, `ninja-build`, `pkg-config`, `libgtk-3-dev` | CI (Linux build) | The compiler and desktop libraries that Flutter needs to build for Linux. |
| `actions/setup-python` | CI | Installs Python for the requirements tool. |
