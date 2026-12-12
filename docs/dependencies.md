# Dependencies

Every dependency is listed here with the reason it is needed (PN-DEV-008).
Add a row in the same change that adds the dependency. Prefer the Dart SDK,
then packages published by the Dart or Flutter teams, then well-maintained
community packages. Never add one just to save a few lines.

## Runtime

| Package | Used by | Why |
|---|---|---|
| — | — | `notebook_core` has no runtime dependencies. UUID generation uses `dart:math`'s `Random.secure()` instead of a UUID package, because the format is a few lines and the secure random source is the part that matters (ADR-0004). |

## Development only

| Package | Used by | Why |
|---|---|---|
| `lints` | all packages | The Dart team's recommended lint set, used by `dart analyze`. |
| `test` | all packages | The standard Dart test runner (PN-DEV-006). |

## Tooling and CI

| Tool | Where | Why |
|---|---|---|
| `openpyxl` 3.1.5 (Python) | `tools/requirements_to_md.py`, CI | Reads the requirements workbook to regenerate its Markdown mirror (PN-DEV-010). |
| `actions/checkout` | CI | Checks out the repository. |
| `dart-lang/setup-dart` | CI | Installs the Dart SDK. Maintained by the Dart team. |
| `actions/setup-python` | CI | Installs Python for the requirements tool. |
