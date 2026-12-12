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

## Development only

| Package | Used by | Why |
|---|---|---|
| `lints` | `notebook_core` | The Dart team's recommended lint set, used by `dart analyze`. |
| `flutter_lints` | `apps/notebook` | The Flutter team's lint set. It adds Flutter-specific checks to `lints`. |
| `flutter_test` (SDK) | `apps/notebook` | Flutter's test tools, for testing screens without a device (PN-DEV-006). |
| `test` | `notebook_core` | The standard Dart test runner (PN-DEV-006). |

## Tooling and CI

| Tool | Where | Why |
|---|---|---|
| `openpyxl` 3.1.5 (Python) | `tools/requirements_to_md.py`, CI | Reads the requirements workbook to regenerate its Markdown mirror (PN-DEV-010). |
| `actions/checkout` | CI | Checks out the repository. |
| `dart-lang/setup-dart` | CI | Installs the Dart SDK. Maintained by the Dart team. |
| `actions/setup-python` | CI | Installs Python for the requirements tool. |
