# ADR-0011: Formatting is stored beside the plain text, and Fleather edits it

- **Status:** Proposed
- **Date:** 2027-01-02
- **Changes:** how ADR-0005 stores formatted text. The rest of ADR-0005 stands.
- **Requirements:** PN-EDT-001, PN-EDT-002, PN-EDT-017, PN-DEV-008, PN-PLT-007

## Context

P4 starts with formatting: bold, italic, headings, lists and checklists in
entries, text boxes and documents (owner's choice, 2027-01-02). This needs a
stored format and an editor. Writing an editor ourselves would mean redoing
cursors, selection, phone keyboards and undo.

ADR-0005 planned one block, with its own id, for each paragraph. Nothing uses
ids of single paragraphs yet.

## Decision

### Stored format

- Writing stays one plain text in the block it has now. Its formatting is kept
  next to it in the same payload, under `format`:

  ```json
  {
    "text": "To buy\nBelt",
    "format": {
      "lines": [
        {"line": 0, "kind": "heading2"},
        {"line": 1, "kind": "check", "done": true}
      ],
      "marks": [{"from": 7, "to": 11, "mark": "bold"}]
    }
  }
  ```

- Lines are counted from 0, and `from` and `to` are places in the text.
  Ordinary lines aren't listed. Text without formatting has no `format`.
- Kinds and marks are stored by name. Formatting that reaches past the text is
  ignored.
- No schema change. Old notes read as they did.
- Paragraph ids wait until a feature needs them, such as a link to a paragraph,
  search results, or joining changes from two devices (P7 and P8).

### Editor

- **Fleather** edits everything except code boxes, which stay plain text with
  coloured words.
- Only `apps/notebook/lib/src/writing/` knows Fleather's format. It converts to
  and from `TextFormat` in `notebook_core`.

## Consequences

- Word count, cards and backups keep using the plain text.
- An older build shows the plain text. If the writing is changed there, its
  formatting may be lost.
- If two devices change the same writing before syncing, the conflict is about
  the whole box, not one paragraph.
- Seven packages are added (`docs/dependencies.md`). If Fleather is abandoned,
  the editor has to be replaced, but the notes stay as they are.
- Links and tables aren't covered yet. PN-EDT-002 asks for both.

## Measured

Time for one typed letter on the owner's PC, in a release build of a small
trial app (middle values):

| Paragraphs | Flutter's text field | Fleather |
|---|---|---|
| 50 | about 14 ms | about 3.5 ms |
| 200 | about 18 ms | about 5 ms |
| 800 | about 61 ms | about 21 ms |

## To check before accepting

1. Typing on the phone: the keyboard, backspace, selecting, and speed in a long
   entry.
2. The owner has tried it and is happy with it.

## Alternatives considered

- **A block for each paragraph now** (ADR-0005): gives ids nothing uses yet, and
  means converting all notes.
- **Storing Fleather's own format:** ties the notes to one editor
  (PN-EDT-017).
- **Markdown as the text:** symbols would show in cards and word counts, and it
  has no underline.
- **`flutter_quill`:** brings many more packages, including native add-ons.
- **`appflowy_editor`:** MPL or AGPL licence, and many packages.
- **`super_editor`:** its stable version is old; the current one is a
  development version.
