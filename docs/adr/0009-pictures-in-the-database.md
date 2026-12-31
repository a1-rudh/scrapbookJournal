# ADR-0009: Pictures are kept inside the encrypted database

- **Status:** Proposed
- **Date:** 2026-12-26
- **Open decision:** none
- **Requirements:** PN-SEC-003, PN-DAT-019, PN-DAT-020, PN-DAT-022,
  PN-DAT-023, PN-DAT-024, PN-SYN-010, PN-PER-006, PN-PER-007, PN-SCR-002

## Context

Step 1 of the scrapbook pages stage lets the owner put pictures from files or
the phone's gallery anywhere on a journal page. A picture is an attachment:
it must have its own identity (PN-DAT-019), the original must be kept
(PN-DAT-020), and it must be encrypted (PN-SEC-003). Backups are one encrypted
database file (ADR-0008), and sync in P8 must carry attachments (PN-SYN-010).

## Decision

- **Where:** the original bytes go into an `attachments` table in the same
  SQLCipher database as the notes (schema version 5), so they are encrypted
  with the same key. Each picture has its own `EntityId` of type `attachment`.
- **Unchanged:** the file is stored exactly as chosen. It is never shrunk or
  converted, so its quality and details (such as the camera's orientation
  note) are kept.
- **Limit:** 50 MB per picture. Larger files are refused with a message.
- **On the page:** a `picture` block points at the attachment by id
  (ADR-0005), so one picture can be on many pages (PN-DAT-022).
- **Shown small:** the picture is decoded only at the size it is shown,
  rounded up in steps of 256 pixels, and only when it is on the screen
  (PN-PER-006, PN-PER-007).
- **Removing:** "Remove from page" takes only the block away, with Undo. The
  picture itself is deleted only when no page and no cover (PN-UI-018) uses
  it any more, the next time an entry or notebook is deleted forever from the
  trash. A marker is kept, as for
  other things deleted forever, so a backup restore doesn't bring it back
  (PN-DAT-023, PN-DAT-024).
- **Backups:** pictures are inside the backup file. A restore copies the
  pictures it doesn't already have.

## Consequences

- One file holds everything, so backups, restores and the "never lose a
  backup's password" rule stay the same. There is no second folder to keep in
  step.
- The database and every backup grow with each picture. Many large photos
  make backups slow to write and copy.
- Sync (P8) must send each picture once, not with every change to the page.

## Validation before acceptance

1. Add a photo taken on the phone and check that it is the right way up.
2. Open an entry with about 20 photos on the phone and check it opens and
   scrolls smoothly.
3. Check backup time and size with about 1 GB of pictures. If either is a
   problem, move the bytes to encrypted files beside the database and keep
   only their details in the table.

## Alternatives considered

- **Encrypted files in a folder beside the database:** better for very large
  collections, but adds a second place to back up and keep in step, and a
  half-written file could be left behind after a crash.
- **Store a smaller copy only:** saves space, but loses the original
  (PN-DAT-020).
- **Point at the original file on the device:** not private, and breaks when
  the file is moved or deleted.
