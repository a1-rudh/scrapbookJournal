# ADR-0010: Drawings are stored as strokes inside an `ink` block

- **Status:** Proposed
- **Date:** 2026-12-27
- **Open decision:** PN-TBD-007 (exact vector stroke encoding)
- **Requirements:** PN-EDT-010, PN-EDT-011, PN-EDT-012, PN-EDT-013,
  PN-EDT-025, PN-EDT-029, PN-SEC-003

## Context

Step 3 of the scrapbook pages stage adds drawing boxes. Handwriting must be
stored as vectors (PN-EDT-010) and stay editable (PN-EDT-011), keeping
position, pressure, colour, thickness and brush (PN-EDT-012). ADR-0005 left
the encoding open as PN-TBD-007 and expected strokes to be stored apart from
the block.

## Decision

- **One block per drawing box:** type `ink`, payload version 1:
  `{"strokes": [...], "labels": [...]}`. It is a row in the existing `blocks`
  table, so the schema stays at version 5, and encryption, backups and the
  trash cover it already.
- **A stroke** is `{"tool", "colour", "width", "points"}`. `tool` is `pen` or
  `highlighter`, `colour` is 0xAARRGGBB, and `width` is in page units.
- **Points** are packed as 32-bit floats (x, y, pressure), little-endian, in
  base64: 16 characters a point. Coordinates start at the box's top left, so
  moving or resizing the box never rewrites its strokes.
- **A label** is `{"id", "x", "y", "text"}`.
- A stroke or label that can't be read is left out when shown.

## Consequences

- Simple, and no new table or dependency.
- **The whole drawing is written again after each change.** This differs from
  ADR-0005's plan to store strokes separately. A line of 200 points takes
  about 3 KB, so 300 such lines take about 1 MB per save. This is an
  estimate; it has not been measured.
- Two devices that change the same drawing before syncing will conflict on
  the whole box (P8), not on single strokes.
- If either becomes a problem, payload version 2 can store strokes in a table
  of their own, and version 1 can be converted without loss.

## Alternatives considered

- **Points as plain JSON numbers:** readable, but larger.
- **A stroke table now:** smaller writes and finer syncing, but a schema step
  and more code before knowing whether it is needed.
- **A picture of the drawing:** not editable, so it fails PN-EDT-011.

## To check before accepting

PN-TBD-007 asks for a benchmark. Measure saving and drawing with a large
drawing on the PC and the phone.
