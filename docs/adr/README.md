# Architecture decision records

Each significant architectural decision is recorded here (PN-DEV-007).
Records are numbered in order and never renumbered. A decision that changes
is superseded by a new record, which links back to the old one.

| ADR | Title | Status | Open decision |
|---|---|---|---|
| [0001](0001-record-architecture-decisions.md) | Record architecture decisions | Accepted | — |
| [0002](0002-flutter-and-dart.md) | Flutter and Dart for the application | Accepted (provisional) | PN-TBD-002 |
| [0003](0003-sqlite-with-sqlcipher.md) | SQLite with SQLCipher for local storage | Accepted | PN-TBD-003 |
| [0004](0004-entity-identity.md) | Permanent UUIDv4 entity identity | Accepted | — |
| [0005](0005-content-block-model.md) | Editor-independent content block model | Accepted | PN-TBD-006 |
| [0006](0006-repository-and-package-layout.md) | Repository and package layout | Accepted | — |
| [0007](0007-key-hierarchy.md) | Key hierarchy for encryption and recovery | Proposed | PN-TBD-004, PN-TBD-005 |
| [0008](0008-backups.md) | Backups are one encrypted database file | Accepted | PN-TBD-014 |
| [0009](0009-pictures-in-the-database.md) | Pictures are kept inside the encrypted database | Proposed | — |
| [0010](0010-stroke-encoding.md) | Drawings are stored as strokes inside an `ink` block | Proposed | PN-TBD-007 |
| [0011](0011-formatted-writing.md) | Formatting is stored beside the plain text, and Fleather edits it | Proposed | — |

## Status values

- **Proposed:** written down, not yet agreed. Work that depends on it may
  prototype but must not ship.
- **Accepted:** agreed. When an ADR resolves an open decision, record the
  resolution in the register's Open Decisions sheet too.
- **Accepted (provisional):** agreed, and work may go ahead, but validation
  is still open. The ADR lists what has to be measured and what would
  reverse the decision.
- **Superseded by ADR-NNNN:** replaced; kept for history.
- **Rejected:** considered and turned down; kept so it isn't proposed again
  without new information.

## Template

```markdown
# ADR-NNNN: Title

- **Status:** Proposed
- **Date:** YYYY-MM-DD
- **Open decision:** PN-TBD-NNN (if any)
- **Requirements:** PN-XXX-NNN, ...

## Context
What forces the decision and what the register requires.

## Decision
What we will do.

## Consequences
What becomes easier, harder or riskier.

## Validation before acceptance
What has to be shown, measured or prototyped first.

## Alternatives considered
What else was looked at and why it lost.
```
