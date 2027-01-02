# Architecture overview

- **Status:** Proposed (Phase P0). Nothing here is frozen until the related
  ADRs in `docs/adr/` are accepted. (Register rule 5)
- **Covers:** PN-SRS-001 v1.0, all modules, at the level needed to start
  P1–P3 without painting later phases into a corner.

This document explains how the pieces fit. The decisions themselves, and the
reasoning for each, are in the ADRs it links to.

## 1. What shapes the architecture

A handful of requirements drive almost every structural choice:

| Driver | Requirements | Consequence |
|---|---|---|
| Private, offline, no cloud needed | PN-GEN-006, PN-GEN-007, PN-GEN-009, PN-SYN-001 | All data and all core features live on the device. The network is optional. |
| Four platforms plus the DIY tablet | PN-PLT-001…008 | One codebase, one data model, platform specifics behind interfaces. |
| Encryption at rest, end-to-end sync | PN-SEC-001…006 | A key hierarchy that exists from P2, even though full key management lands in P6. |
| Stable identity everywhere | PN-DAT-001…003, PN-DAT-025…027, PN-DOC-003, PN-DOC-015 | Every addressable thing has a UUIDv4 from birth; references never use positions. |
| Editor-independent content | PN-EDT-017, PN-EXP-011 | Content is stored in our own versioned block format, not an editor library's format. |
| Sync replicates changes, not files | PN-SYN-009, PN-SYN-011…014, PN-SYN-019 | Every write is recorded as a change from P2 onward, so sync in P8 doesn't need a data migration. |
| Low memory | PN-PER-001…013 | Paged queries, lazy loading, thumbnails, visible-region canvas rendering; AI and video kept out of the core process. |
| Optional heavy features | PN-AI-001, PN-PER-011, AT-018 | The app must be complete with no AI model and no video renderer installed. |

## 2. Layers and packages

The code lives in one Git repository as a Dart pub workspace
([ADR-0006](../adr/0006-repository-and-package-layout.md)).

```
┌──────────────────────────────────────────────────────────────────┐
│ apps/notebook            Flutter UI: dashboard, editors, canvas   │  P1+
├──────────────────────────────────────────────────────────────────┤
│ Application services     Use cases: create entry, move page,      │  P2+
│                          trash/restore, link, search, export      │
├───────────────┬───────────────┬───────────────┬──────────────────┤
│ notebook_core │ notebook_     │ notebook_     │ notebook_sync     │
│ domain model, │ storage       │ crypto        │ change journal,   │
│ identity,     │ SQLite +      │ key hierarchy,│ E2E encrypted     │
│ rules, content│ SQLCipher,    │ AEAD, KDF via │ replication       │
│ block model   │ migrations,   │ established   │                   │
│ (pure Dart)   │ FTS index,    │ libraries     │                   │
│               │ attachments   │               │                   │
│  P0–P3        │  P2           │  P6           │  P8               │
├───────────────┴───────────────┴───────────────┴──────────────────┤
│ Platform adapters  secure storage, biometrics, file access,      │
│                    stylus input, share sheet, notifications      │
└──────────────────────────────────────────────────────────────────┘
        Out of process, loaded only on demand (PN-PER-011):
        local AI inference (P9) · video rendering (P10)
```

Dependency rules:

- `notebook_core` depends on nothing but the Dart SDK. No Flutter, no
  `dart:io`, no database. Everything else may depend on it. (PN-PLT-007,
  PN-EDT-017)
- Storage, crypto and sync depend on core, never on the UI.
- The UI talks to application services, not to SQL or to crypto primitives.
- Anything platform-specific sits behind an interface defined in core or in
  the service layer, with one implementation per platform. (PN-PLT-007)

## 3. Domain model

The register describes the model in some detail. In outline:

**Items** are the user-facing top-level things (PN-DAT-003): Journal Entry,
Notebook Document, Scrapbook Record, Idea, Goal, Activity, Learning Subject
and its records, Project, Person, Publication.

**Subordinate addressable objects** belong to an Item but can still be
referenced on their own: Document Page, Content Surface, Content Block,
Attachment reference, Stroke data.

**Organising objects:** Notebook, Collection, Tag, Relationship, Custom
metadata field.

Key rules, each traceable to the register:

- Every persistent, independently addressable entity has a permanent UUIDv4
  `EntityId` ([ADR-0004](../adr/0004-entity-identity.md); PN-DAT-001).
  Moving keeps it; duplicating creates a new one (PN-DAT-026, PN-DAT-027).
- **Notebook membership is not ownership** (PN-DAT-005). An Item has at most
  one primary notebook (PN-DAT-007) and may have none (PN-DAT-006). Deleting a
  notebook or a collection never deletes content (PN-DAT-009, PN-DAT-010).
- **Collections** reference Items many-to-many (PN-DAT-008).
- **Ownership** is a strict tree: a Notebook Document owns an ordered list of
  Document Pages, each page in exactly one document at a time (PN-DOC-002,
  PN-DOC-004). A Journal Entry or a Document Page owns one Content Surface
  (PN-DAT-028). A surface owns its Content Blocks.
- **Attachments** are independent entities with their own identity
  (PN-DAT-019). Blocks hold references to them, so one attachment can be used
  by many blocks and survives until its last reference is gone and the user
  confirms deletion (PN-DAT-022…024).
- **Relationships** are typed edges between any two addressable entities,
  directional or not, with predefined and user-defined types
  (PN-DAT-031…034). AI-suggested relationships are stored apart until the user
  approves them (PN-DAT-035).
- **Tags** attach to Items and to Content Blocks, can be flat or
  hierarchical, never inherit implicitly and can't form cycles
  (PN-DAT-011…014).
- **One Activity entity** covers tasks, scheduled events and completed logs
  for both goals and projects, with type-specific data in separate tables
  (PN-ACT-001…003, PN-ACT-007, PN-PRJ-010). How Learning Sessions fit in is
  open (PN-TBD-009).
- **Journal date is not creation time** (PN-JRN-005). An entry has a journal
  date chosen by the user, independent of `createdAt`. Days are derived by
  grouping on journal date (PN-JRN-009), so there is no daily-document
  entity and no one-entry-per-day limit (PN-JRN-002…004).
- **Lifecycle:** Active → Trashed → Purged (PN-HIS-010). Trashing a
  document trashes the pages it owns, and restoring brings them back
  (PN-DOC-013, PN-DOC-014). Its pages keep their own state and can't be reached
  while it is in the trash, so a page trashed earlier on its own stays there
  when the document comes back. Purge is an explicit user action (PN-HIS-012)
  and may leave a minimal tombstone so references stay resolvable
  (PN-DAT-036; retention is PN-TBD-011).
- A central **addressable-object registry** records every entity's id, type
  and lifecycle state, so any reference can be validated without knowing
  which table it points into (PN-DAT-004, PN-DAT-034).

## 4. Content

Text, images, drawings and other content live in **Content Blocks** on a
**Content Surface** ([ADR-0005](../adr/0005-content-block-model.md)).

- A surface has a layout mode: **paginated** (blocks in order) or
  **canvas** (blocks placed by position, size and stacking order)
  (PN-DAT-029, PN-DAT-030, PN-EDT-004, PN-EDT-005, PN-EDT-009).
- Each paragraph-level element (paragraph, heading, list item, checklist
  item, table, image, ink, embed) is its own block with its own permanent id.
  That is what lets tags, links, search hits and sync conflicts point at a
  single paragraph (PN-DAT-011, PN-DAT-025, PN-SRC-004, AT-012).
- Formatting is kept beside the plain text of a block (ADR-0011, proposed).
- Block payloads use our own versioned format, so the rich-text editor can be
  replaced without migrating user data (PN-EDT-017). Markdown import and
  export map onto it (PN-EDT-003, PN-EXP-001).
- Handwriting is vector strokes (position, pressure, colour, thickness,
  brush), stored compactly and rendered to raster previews only as a cache
  (PN-EDT-010…014; encoding is PN-TBD-007).

## 5. Persistence

- One SQLite database per vault, encrypted with SQLCipher
  ([ADR-0003](../adr/0003-sqlite-with-sqlcipher.md); PN-SEC-002,
  PN-TBD-003).
- Attachments are stored as separately encrypted files outside the database,
  addressed by attachment id, with originals kept untouched and derivatives
  (thumbnails, previews) marked as such (PN-SEC-003, PN-DAT-020, PN-DAT-021).
- **Working changes** are saved continuously, a few seconds after typing
  stops. **Revisions** are immutable snapshots taken at meaningful points
  such as closing an entry, a long pause or an explicit save, never per
  keystroke (PN-HIS-001…006). The snapshot and dedup mechanism is
  PN-TBD-008.
- Every write also records the change in a local **change journal**: which
  entity changed, and its new version. Only the latest change to each entity is
  kept, so saving every few seconds doesn't fill it up. P8 sync reads this
  journal instead of copying the database file (PN-SYN-009), and adds which
  device made the change.
- Queries that can grow are paged (PN-PER-009). Large documents and canvases
  load page by page and region by region (PN-PER-005, PN-PER-008).
- Content revisions, sync events and security audit events are separate
  records (PN-HIS-009).

## 6. Security

Covered in full by [`docs/security/threat-model.md`](../security/threat-model.md)
and [ADR-0007](../adr/0007-key-hierarchy.md). In short:

- A random **data-encryption key** protects everything. It is stored only in
  wrapped form: once under a key derived from the master password with a
  memory-hard KDF, once under the offline recovery secret, and optionally
  once under a key held by the OS keystore for biometric unlock
  (PN-SEC-009…016).
- The database, each attachment, backups and sync payloads use separate
  subkeys derived from the data key (PN-SEC-001…005).
- The sync server only ever stores ciphertext and never holds a key that
  can decrypt it (PN-SEC-006).
- Sharing uses its own keys and its own copies of approved publications.
  Nothing a recipient receives can open the private vault (PN-SHR-006,
  PN-VPT-007).
- Only established cryptographic libraries are used (PN-SEC-007,
  PN-SEC-008).

## 7. Optional and heavy modules

Local AI (P9) and video rendering (P10) run as separate processes or isolates,
started only when the user asks for them and stopped afterwards
(PN-PER-011, PN-AI-006). The assistant is read-only by default; any change
it proposes goes through the same application services as a user edit, after
the user approves it (PN-AI-008…011). The app is fully usable with neither
installed (AT-018).

## 8. Quality and workflow

- Each significant feature ships with automated tests whose names carry the
  requirement IDs they cover (PN-DEV-006, PN-DEV-011).
- CI runs formatting, static analysis and tests on every push
  (`.github/workflows/ci.yml`), and checks that the requirements mirror
  matches the workbook (PN-DEV-010).
- The 20 acceptance scenarios (AT-001…AT-020) become end-to-end tests as the
  features they exercise land.
- Performance regression tests join release validation in P12
  (PN-PER-015).

## 9. Open decisions and when they must be closed

| Decision | Needed before | Where it is handled |
|---|---|---|
| PN-TBD-002 Flutter suitability | Accepted provisionally; benchmarks from the end of P1 | [ADR-0002](../adr/0002-flutter-and-dart.md) |
| PN-TBD-001 Minimum OS versions | After the P1 benchmark | P1 uses Flutter's defaults until then |
| PN-TBD-003 Database and encryption | Decided in P2 | [ADR-0003](../adr/0003-sqlite-with-sqlcipher.md) |
| PN-TBD-006 Content-block serialisation | P3 | [ADR-0005](../adr/0005-content-block-model.md) |
| PN-TBD-009 Activity / Learning Session schema | P2 schema design | Schema ADR in P2 |
| PN-TBD-008 Revision snapshots and dedup | P3 (first revisions) | ADR in P3 |
| PN-TBD-011 Purge and tombstones | P2 (lifecycle states) | ADR in P2 |
| PN-TBD-007 Stroke encoding | P4 | Proposed in ADR-0010 |
| PN-TBD-004 Recovery phrase format | P6 | [ADR-0007](../adr/0007-key-hierarchy.md) |
| PN-TBD-005 Biometric key protection | P6 | [ADR-0007](../adr/0007-key-hierarchy.md) |
| PN-TBD-014 Backup frequency and retention | Done | [ADR-0008](../adr/0008-backups.md) |
| PN-TBD-019 Incremental and per-notebook export | P7 | — |
| PN-TBD-012 Sync conflict rules by type | P8 | — |
| PN-TBD-013 Remote VPS access | P8 | — |
| PN-TBD-015 Device registration limits | P8 | — |
| PN-TBD-016, PN-TBD-017 AI models and hardware | P9 | — |
| PN-TBD-018 Browser-based Viewer Party | P10 | — |
| PN-TBD-010 Smart collections | After manual collections | — |
| PN-TBD-020 Third-party import formats | Not yet scheduled | — |
| PN-TBD-021 Multiple Git paths across devices | P11 | — |
| PN-TBD-022 RAM and install-size budgets | P12 (profiling from P1) | — |
