# ADR-0004: Permanent UUIDv4 entity identity

- **Status:** Accepted, 2026-12-13
- **Date:** 2026-12-12
- **Requirements:** PN-DAT-001…004, PN-DAT-019, PN-DAT-025…027, PN-DAT-034,
  PN-DOC-003, PN-DOC-008, PN-DOC-015, PN-JRN-013, PN-IDM-005, PN-SEC-020,
  AT-003, AT-004, AT-011

## Context

The register requires every persistent, independently addressable entity to
have a permanent UUIDv4 identity (PN-DAT-001), and it is strict about
identity surviving moves. Entries move between notebooks (PN-JRN-013,
AT-003). Pages move between documents (PN-DOC-008, AT-004). Ideas turn into
projects (PN-IDM-005, AT-011). Blocks move between surfaces (PN-DAT-027).
References must resolve through these ids, never through positions
(PN-DOC-015). Ids are also created on several devices that sync later, with
no central server handing them out (PN-SYN-003).

## Decision

- A single value type, `EntityId` in `notebook_core`, represents every
  entity's identity. It holds the canonical lower-case, hyphenated text form
  of a version 4 UUID.
- New ids come from the platform's cryptographically secure random number
  generator (`Random.secure()`), so devices can create them independently
  with no realistic chance of a collision.
- An id is assigned when an entity is created and never changes. Moving
  keeps the id. Duplicating creates a new one (PN-DAT-026, PN-DAT-027).
- Converting an idea into a project or goal keeps the idea's own id and
  history, and links it to the new entity by a relationship, instead of
  silently swapping the id (PN-IDM-005). The schema details come in P5.
- Parsing accepts only well-formed version 4 UUIDs. A parse error never
  includes the rejected text, because that text might be user content that
  ends up in a log (PN-SEC-020).
- An addressable-object registry table records every id with its entity type
  and lifecycle state, so a reference can be validated without knowing which
  table it points into (PN-DAT-004, PN-DAT-034). This lands with the schema
  in P2.
- How ids are stored on disk (16-byte BLOB or 36-character TEXT) is decided
  with the P2 schema, after measuring index size and speed on the slowest
  device.

## Consequences

- Any reference to any entity is just an `EntityId`, which works the same in
  storage, sync, export and links.
- Version 4 UUIDs are random, so they don't sort by creation time and spread
  inserts across a B-tree index. At the expected size of a personal notebook
  this cost is small, and the register asks for v4 specifically.
- The id itself carries no information about the entity, its time of creation
  or the device that made it. That is a small privacy benefit.

## Status of implementation

`EntityId` is implemented in
`packages/notebook_core/lib/src/identity/entity_id.dart`, with tests in
`packages/notebook_core/test/identity/entity_id_test.dart`. Requirements
covered so far: PN-DAT-001 (format and generation) and PN-SEC-020 (errors).
The registry and storage parts come in P2.

## Alternatives considered

- **UUIDv7 (time-ordered):** better index locality, but leaks creation time,
  and the register asks for v4.
- **Auto-increment integers:** clash across devices and break when content
  moves between databases.
- **Content hashes as ids:** change whenever content changes, which defeats
  permanent identity.
