# ADR-0005: Editor-independent content block model

- **Status:** Accepted, 2026-12-13
- **Date:** 2026-12-12
- **Open decision:** PN-TBD-006 (exact content-block serialisation format)
- **Requirements:** PN-EDT-001…017, PN-DAT-011, PN-DAT-025…030,
  PN-DOC-010, PN-DOC-011, PN-JRN-011, PN-SRC-004, PN-EXP-001…003,
  PN-EXP-011, PN-SYN-019, AT-005, AT-012

## Context

Journal entries and document pages hold rich text, images, drawings and other
media, in either a paginated flow or an infinite canvas (PN-DOC-011,
PN-EDT-004, PN-EDT-005). The stored format must not depend on whichever editor
library is used (PN-EDT-017). It must still be exportable to plain Markdown and
JSON (PN-EXP-001, PN-EXP-002, PN-EXP-011). Tags, search results and sync
conflicts need to be able to point at a single paragraph or block
(PN-DAT-011, PN-SRC-004, AT-012). Blocks keep their identity when moved and
get a new one when duplicated (PN-DAT-025…027).

## Decision

### Structure

```
Journal Entry or Document Page
  └── Content Surface (one per owner)    id, ownerId, layoutMode
        └── Content Block (many)          id, surfaceId, type,
                                          payloadVersion, payload,
                                          placement
```

- **Content Surface:** one per Journal Entry or Document Page (PN-DAT-028).
  Its `layoutMode` is `paginated` or `canvas` (PN-DAT-029).
- **Scrapbook pages (owner's choice, 2026-12-13):** an entry starts as plain
  writing on a `paginated` surface. Adding a picture or a drawing turns the
  surface into a `canvas` with a fixed width, where every block can be placed
  freely. A `canvas` without a width is endless.
- **Content Block:** the smallest independently addressable unit of content,
  with its own permanent `EntityId` (PN-DAT-025).
- **Granularity:** each paragraph-level element is one block: paragraph,
  heading, list item, checklist item, quote, code, table, image, file, ink,
  link preview, embed. This is what lets a tag, a search hit or a link point
  at a single paragraph.

### Placement

- **Paginated surfaces** order blocks by a fractional index key: a string
  that sorts between its neighbours. Moving a block changes only that block's
  key, never its neighbours', which keeps sync conflicts small (PN-DAT-030).
  List nesting is an indent level on the block.
- **Every block keeps its order key, also on a canvas.** A phone uses it to show
  a scrapbook page as one readable column (PN-EDT-019).
- **Canvas surfaces** place blocks by `x`, `y`, `width`, `height`,
  `rotation` and a stacking order `z` (PN-EDT-008, PN-EDT-009,
  PN-DAT-030). Coordinates are in canvas units, independent of screen size.
- A block's placement is stored apart from its payload, so moving or resizing
  a block doesn't rewrite its content.

### Payloads

- Each block type has its own payload schema with a `payloadVersion`. When a
  schema changes, the version is raised and a migration is written. Old
  payloads are never reinterpreted silently.
- **Text payloads** are a list of text runs, each with a set of marks (bold,
  italic, underline, strikethrough, code, link with target). A link can
  target a URL or an `EntityId` (PN-JRN-007, PN-DOC-009).
- **Media blocks** reference an Attachment by id and never embed the file. So
  one attachment can appear in many blocks, and removing one block leaves
  the others intact (PN-DAT-022, PN-DAT-023, AT-005, AT-006).
- **Ink blocks** reference stroke data stored separately in a compact
  encoding (PN-EDT-010…012). The encoding is PN-TBD-007, decided in P4.
  (2026-12-27: ADR-0010 proposes keeping the strokes in the block's own
  payload instead.)
- **Unknown block types or newer payload versions** from a newer app version
  are kept and passed through untouched. They are shown as an "unsupported
  block" placeholder, never dropped. This matters once devices sync and may run
  different app versions.

### Serialisation (PN-TBD-006)

- **In P2**, the writing of an entry is one `text` block, version 1, with the
  payload `{"text": "..."}`. P3 adds formatting and splits it into paragraphs
  as version 2.
- **Scrapbook pages (step 1, 2026-12-26):** a picture is a `picture` block,
  version 1, with the payload `{"picture": "<attachment id>"}` (ADR-0009). The
  canvas is 800 units wide and grows downwards. The text block's height is 0,
  meaning it grows with its text.
- **Text boxes (step 1b, 2026-12-27):** other writing on a page is a
  `text_box` block, version 1, with the payload
  `{"text": "...", "look": "lined", "label": ""}`. The look is one of `lined`,
  `plain`, `code` or `sticky`, stored by name; an unknown look reads as
  `lined`. The entry's own `text` block gains the same `look` and `label`
  keys, so it can be styled too. Both may also have `colour` (one of nine
  names, such as `blue`) and `language` (the language of a code box, such as
  `python`); null or missing means none, and an unknown name reads as none. A block's `rotation` is in degrees, from 0 up
  to 360; pictures use it, text boxes don't yet.

- **Templates (P3 step 1, 2027-01-01):** a box may also have `prompt`, the
  question an empty box from a template shows. A `picture` block whose
  `picture` is null is a spot that waits for a picture. A text box's height is
  how tall it was when last shown on the whole page, or 0 if not known; it
  still grows with its text. A box may start with text of its own, such as
  empty guitar tab lines (step 2); that is ordinary text once saved.
- **The owner's templates (P3 step 3, 2027-01-01):** a template is an entity
  with a surface and blocks of its own, exactly like an entry. Saving a page
  as a template, and starting an entry from one, copies the page with new ids
  (PN-DAT-027). Pictures aren't copied; both pages point to the same one.
- **The split into paragraphs moved to P4** (owner's choice, 2026-12-31),
  together with the new editor, headings and lists. Where this ADR says P3
  for that, read P4.
- **Formatting (P4, 2027-01-02):** ADR-0011 proposes keeping the formatting
  beside the plain text in the same block, and leaving the split into
  paragraphs until a feature needs their ids.
- **Proposed:** JSON payloads in a versioned envelope,
  `{"t": type, "v": payloadVersion, "d": data}`. JSON is readable, easy to
  debug and maps directly onto the JSON export (PN-EXP-002).
- **Revisit** with measurements in P3. If parsing cost or size on the slowest
  device is too high, switch the storage encoding to a binary form (such as
  CBOR) with the same logical schema. The export stays JSON either way.

### Editor mapping

The editor library, chosen in P3 or P4, works on an in-memory view of the
blocks. A small adapter converts between the editor's own document model and
our blocks in both directions. Only the adapter knows the editor's format
(PN-EDT-017).

### Markdown

Markdown import and export map paragraphs, headings, lists, checklists,
quotes, code, tables and links one-to-one (PN-EDT-003, PN-EXP-001). Content
Markdown can't express, such as canvas placement, ink or tags on blocks, goes
into the JSON export and into front matter or sidecar files. The exact
mapping is specified in P3.

## Consequences

- Content survives a change of editor, and export doesn't depend on the
  editor's format.
- Per-paragraph ids make tagging, linking, search and sync precise. The cost
  is more rows than storing one document per entry. Paged loading keeps
  memory bounded (PN-PER-005).
- The editor adapter is extra code to write and test, and it is where most
  round-trip bugs will hide. It needs property-style tests:
  blocks → editor → blocks must not change.

## Validation before acceptance

1. Prototype the adapter with at least one candidate Flutter editor, and show
   a lossless round trip for every text block type.
2. Measure load and save time for an entry of about 2,000 blocks on the
   slowest device.
3. Show that moving a block between a paginated surface and a canvas keeps
   its id and payload.

## Alternatives considered

- **Store the editor's native document format (Quill Delta, AppFlowy JSON,
  ProseMirror JSON):** fastest to build, but ties the data to one editor
  forever, which conflicts with PN-EDT-017.
- **Store Markdown as the source of truth:** easy to read, but can't represent
  canvas placement, ink, block ids or per-block tags.
- **One block per entry, with the whole document in one payload:** simple, but
  makes paragraph-level tags, search hits, links and sync merging impossible
  or fragile.
