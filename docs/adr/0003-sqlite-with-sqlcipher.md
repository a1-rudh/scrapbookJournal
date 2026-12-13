# ADR-0003: SQLite with SQLCipher for local storage

- **Status:** Accepted, 2026-12-13
- **Date:** 2026-12-12
- **Open decision:** PN-TBD-003 (exact database and encryption
  implementation)
- **Requirements:** PN-SEC-001…003, PN-SEC-019, PN-SEC-022, PN-SYN-009,
  PN-SRC-001, PN-SRC-005, PN-PER-009, PN-PER-010, PN-DAT-019…024,
  PN-HIS-003, AT-014

## Context

All private data must be encrypted at rest (PN-SEC-001), and database
encryption must be supported (PN-SEC-002). Search must work locally
(PN-SRC-001, PN-SRC-005). Queries must be paged (PN-PER-009). Sync must copy
changes, not the live SQLite file (PN-SYN-009), which tells us the register
already expects SQLite. Attachments need their own protection (PN-SEC-003)
and their own identity and reference counting (PN-DAT-019…024).

## Decision

- **One SQLite database per vault, encrypted with SQLCipher.** SQLCipher
  encrypts every database page, and authenticates it, using established
  algorithms (PN-SEC-007).
- **Open the database with a raw 256-bit key**, not a passphrase. The key is
  a subkey derived from the vault's data key (ADR-0007). This keeps password
  handling in one place, our own KDF, instead of also relying on SQLCipher's
  internal passphrase derivation.
- **Use SQLite's FTS5 full-text index** inside the same encrypted database,
  so the search index is protected as well (PN-SRC-005, PN-SEC-001).
- **Store attachments as files outside the database**, each encrypted on its
  own with an authenticated cipher. The database holds only metadata,
  references and hashes. Large files don't bloat the database or the change
  journal, and they can sync one at a time (PN-SEC-003, PN-SYN-010).
- **Use write-ahead logging (WAL)** for frequent small writes (PN-HIS-003).
  The WAL file is encrypted by SQLCipher like the main file.
- **Use the `sqlite3` package directly**, with its ready-made SQLCipher
  builds. `drift` adds type-safe queries, but also generated code and two more
  tools. Our tables are few, and they sit behind the repository interfaces, so
  `drift` can still be added later.

## Consequences

- A copied database or WAL file is unreadable without the key (AT-014,
  PN-SEC-022).
- Every platform needs a native SQLCipher build. Packaging it for the DIY
  tablet's Linux board must be checked.
- Encryption adds some CPU cost to every page read and write. It should be
  small, but has to be measured on the slowest target.
- Temporary files that SQLite creates must stay inside the encrypted
  database's control. Settings such as `temp_store` need to be chosen so no
  plaintext spills to disk (PN-SEC-019).

## Validation before acceptance

1. Open, read and write an encrypted database on Windows, Android, iOS,
   Linux x64 and the tablet's Linux board.
2. Confirm FTS5 is available in the SQLCipher build on each of them.
3. Confirm that a copied `.db` file and `-wal` file can't be opened or
   meaningfully read without the key (the first half of AT-014).
4. Confirm that changing bytes in a copied database file is detected, not
   silently accepted.
5. Measure insert, update and query times on the slowest device with about
   10,000 entries.

### Results in P2 (2026-12-13)

`apps/notebook/benchmark/storage.dart`, in a release build with 10,000 made-up
entries and SQLCipher 4.21.0, on the PC and phone described in ADR-0002:

| | PC | Phone |
|---|---|---|
| Open an existing database | 8 ms | 14 ms |
| Save one entry: usual, slowest of 100 | 0.9 ms, 1.7 ms | 0.3 ms, 63 ms |
| Read the newest 50 entries: usual, slowest of 100 | 0.5 ms, 13.6 ms | 0.4 ms, 11.8 ms |

| Validation step | Result |
|---|---|
| 1. Encrypted database on each platform | Passed on Windows and Android. CI runs the tests on Linux x64. iOS and the tablet are still to do. |
| 2. FTS5 is available | Passed in the Windows tests. CI checks Linux x64. Not checked on Android. |
| 3. Copied files can't be read | Passed for the database. The log file holds no readable text. |
| 4. Changed bytes are detected | Passed for a change in the first page. |
| 5. Speed with 10,000 entries | Passed on the PC and phone. The slowest device, the tablet, is still to do. |

The ids are stored as 36-character text (ADR-0004). That is fast enough here,
and easier to inspect than 16 bytes.

## Alternatives considered

- **Plain SQLite with application-level field encryption:** the schema,
  indexes and search index would leak structure and content. Hard to get
  right.
- **An embedded document or key-value store (Isar, Hive, ObjectBox and
  similar):** weaker relational queries for a model built on references and
  relationships, and less mature encryption across all platforms.
- **Attachments as BLOBs in the database:** makes the database large, slows
  backups and complicates per-file sync.
