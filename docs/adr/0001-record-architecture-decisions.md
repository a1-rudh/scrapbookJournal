# ADR-0001: Record architecture decisions

- **Status:** Accepted, 2026-12-13
- **Date:** 2026-12-12
- **Requirements:** PN-DEV-007, PN-DEV-010, PN-DEV-012, PN-DEV-013

## Context

The register leaves 22 decisions open and says they must be resolved before
the affected module is implemented (register rule 5). Several people and
coding agents (Codex, Claude) will work on the code over a long time. Each
needs to know what was decided and why, without re-deriving it from the
code or a chat log (PN-DEV-012).

## Decision

- Architectural decisions are recorded as short Markdown ADRs in `docs/adr/`,
  using the template in `docs/adr/README.md`.
- An ADR starts as **Proposed**. It becomes **Accepted** only when the owner
  agrees to it. Its validation step, if any, must be done first.
- When an ADR resolves a `PN-TBD-NNN` item, the resolution is also written
  in the workbook's Open Decisions sheet, and the Markdown mirror is
  regenerated (PN-DEV-010).
- An ADR never adds a product requirement. If writing one shows that a
  requirement is missing, the gap is raised as a question for the register
  instead (PN-DEV-013).

## Consequences

- There is one place to look for why the code is shaped the way it is.
- Writing an ADR costs a little time up front for each significant choice.

## Alternatives considered

- **Decisions only in the workbook:** the Open Decisions sheet has room for a
  one-line resolution, but not for context, options and trade-offs.
- **Decisions in commit messages or chat:** hard to find later, and invisible
  to a coding agent starting a fresh session.
