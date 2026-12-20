# ADR-0008: Backups are one encrypted database file

- **Status:** Accepted
- **Date:** 2026-12-13
- **Open decision:** PN-TBD-014 (backup frequency and retention), resolved here
- **Requirements:** PN-SEC-004, PN-SEC-009, PN-EXP-006, PN-EXP-009,
  PN-EXP-010, AT-013

## Context

The key to the notes never leaves the device (ADR-0007). If the device is
lost or reset, or the Android app is uninstalled, the notes are gone. A backup
must open anywhere, so it needs a key the user carries: a password.

## Decision

- **The file** is an SQLCipher database with the same tables as the notes.
  SQLCipher turns the password into a key with PBKDF2-HMAC-SHA512 (256,000
  rounds), encrypts with AES-256 and signs every page with HMAC-SHA512. We write
  no cryptography of our own (PN-SEC-008).
- **Every new backup is opened again and checked** page by page. The copy in the
  user's chosen place is then compared with it byte by byte.
- **A restore adds to the notes** (owner's choice). Things are the same if they
  have the same id, and the one that changed last wins. An entry and its page
  count as one thing. Tags with the same name become one tag. Either all of it
  is added or none.
- **A restore can be undone** until something new is written. The app first
  keeps a copy of the notes, locked with the vault's own key.
- **The user makes each backup by hand**, because it needs the password, which
  the app doesn't store. The app suggests one when the last is over a week old
  and something has changed (owner's choice). The user decides which old files
  to keep or delete.
- **Notes that can't be opened can be put aside** in a folder of their own, so
  that a backup can be restored. The app doesn't delete them.

## Consequences

- Backups also move notes between the PC and the phone until sync arrives (P8).
- A forgotten backup password can't be recovered. The app says so first.
- Anyone with the file can guess passwords without limit. The app asks for at
  least 8 characters and suggests several words.
- PBKDF2 resists guessing on graphics cards less well than Argon2id, which
  ADR-0007 plans for the master password. Look at this again in P6.
- Two notebooks with the same name stay separate, and two PostIts can have the
  same number.
- Pictures, drawings and older versions (PN-EXP-007, PN-EXP-008) must join the
  backup when they are built. A new table must be added to `merge.dart`.
- Old backups must keep opening. `schema.dart` updates them like the notes.

## Alternatives considered

- **A ZIP file with its own encryption:** one more library and file format, and
  a second way of reading and writing every note.
- **Argon2id now:** SQLCipher doesn't offer it, so it would need another crypto
  library before the one for P6 has been chosen.
- **Replacing the notes on restore:** loses what was written since the backup.
- **Automatic backups:** the app would have to store the password.
- **`file_selector` for choosing files:** on Windows it needs Developer Mode, and
  on Android it can't save. The app calls the system's own windows directly.
