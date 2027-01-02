import 'package:sqlite3/sqlite3.dart';

import 'vault_exception.dart';

/// Brings [database] up to the newest version of the tables.
///
/// Each step runs once, and all of them succeed or none do. Never change a
/// step after it has been released: add another one.
///
/// Tests can stop at the version in [upTo], to make a database like an older
/// app did.
void updateSchema(Database database, {int? upTo}) {
  final newest = upTo ?? _steps.length;
  final version = database.userVersion;
  if (version > newest) {
    throw const VaultException(VaultProblem.tooNew);
  }
  if (version == newest) return;
  database.execute('BEGIN IMMEDIATE');
  try {
    for (final step in _steps.take(newest).skip(version)) {
      database.execute(step);
    }
    database
      ..userVersion = newest
      ..execute('COMMIT');
  } on Object {
    database.execute('ROLLBACK');
    rethrow;
  }
}

const _steps = [
  _version1,
  _version2,
  _version3,
  _version4,
  _version5,
  _version6,
  _version7,
  _version8,
  _version9,
];

const _version1 = '''
-- Everything that has a permanent id (PN-DAT-001, PN-DAT-004). References
-- point here, whatever the type. Trash only changes the state (PN-HIS-010).
CREATE TABLE entities (
  id TEXT NOT NULL PRIMARY KEY,
  type TEXT NOT NULL,
  state TEXT NOT NULL DEFAULT 'active'
    CHECK (state IN ('active', 'trashed', 'purged')),
  version INTEGER NOT NULL DEFAULT 1
) WITHOUT ROWID, STRICT;

-- Times are microseconds since 1970, in UTC.
CREATE TABLE notebooks (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  is_pinned INTEGER NOT NULL DEFAULT 0 CHECK (is_pinned IN (0, 1)),
  is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1))
) WITHOUT ROWID, STRICT;

CREATE TABLE tags (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  name TEXT NOT NULL
) WITHOUT ROWID, STRICT;

-- The writing itself is in blocks. The date is text, such as 2026-12-13.
CREATE TABLE entries (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  title TEXT NOT NULL,
  date TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  notebook_id TEXT REFERENCES notebooks (id),
  mood TEXT,
  up_to TEXT NOT NULL DEFAULT '',
  post_it_number INTEGER
) WITHOUT ROWID, STRICT;
CREATE INDEX entries_newest_first
  ON entries (date DESC, created_at DESC, id);
CREATE INDEX entries_in_notebook
  ON entries (notebook_id, date DESC, created_at DESC, id);

CREATE TABLE entry_tags (
  entry_id TEXT NOT NULL REFERENCES entries (id),
  tag_id TEXT NOT NULL REFERENCES tags (id),
  position INTEGER NOT NULL,
  PRIMARY KEY (entry_id, tag_id)
) WITHOUT ROWID, STRICT;
CREATE INDEX entries_with_tag ON entry_tags (tag_id);

-- The page of one entry, or later of one document page (PN-DAT-028). A
-- canvas with a width is a scrapbook page; without one it is endless
-- (ADR-0005).
CREATE TABLE surfaces (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  owner_id TEXT NOT NULL UNIQUE REFERENCES entities (id),
  layout_mode TEXT NOT NULL CHECK (layout_mode IN ('paginated', 'canvas')),
  width REAL
) WITHOUT ROWID, STRICT;

-- The pieces of a page: writing, pictures, drawings (PN-DAT-025). Every
-- block has a reading order, so a scrapbook page can also be read from top
-- to bottom on a phone. Only blocks on a canvas have a place (PN-DAT-030).
CREATE TABLE blocks (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  surface_id TEXT NOT NULL REFERENCES surfaces (id),
  reading_order TEXT NOT NULL,
  type TEXT NOT NULL,
  payload_version INTEGER NOT NULL,
  payload TEXT NOT NULL,
  x REAL,
  y REAL,
  width REAL,
  height REAL,
  rotation REAL,
  z INTEGER
) WITHOUT ROWID, STRICT;
CREATE INDEX blocks_on_surface ON blocks (surface_id, reading_order, id);

-- The latest change to each thing, in order, for sync in P8 (PN-SYN-009).
CREATE TABLE changes (
  number INTEGER PRIMARY KEY AUTOINCREMENT,
  entity_id TEXT NOT NULL UNIQUE REFERENCES entities (id),
  version INTEGER NOT NULL,
  changed_at INTEGER NOT NULL
) STRICT;
''';

const _version2 = '''
-- What the app remembers about this device, such as the time of the last
-- backup. Not part of the notes, so backups leave it out.
CREATE TABLE device_facts (
  name TEXT NOT NULL PRIMARY KEY,
  value INTEGER
) WITHOUT ROWID, STRICT;
''';

const _version3 = '''
-- When something went to the trash, and for an entry, the notebook it went
-- with. Something deleted for good keeps only its row here, as 'purged', so
-- that a backup can't bring it back (PN-DAT-036).
ALTER TABLE entities ADD COLUMN trashed_at INTEGER;
ALTER TABLE entities ADD COLUMN trashed_with TEXT;
''';

const _version4 = '''
-- Where the owner put each notebook card. Null until they move it; then
-- smaller comes first (PN-UI-004).
ALTER TABLE notebooks ADD COLUMN position REAL;

-- Collections and what they hold, which can be notebooks and entries
-- (PN-UI-006, PN-DAT-008). What a collection holds is part of the
-- collection: changing it counts as a change to the collection.
CREATE TABLE collections (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL
) WITHOUT ROWID, STRICT;

CREATE TABLE collection_items (
  collection_id TEXT NOT NULL REFERENCES collections (id),
  item_id TEXT NOT NULL REFERENCES entities (id),
  added_at INTEGER NOT NULL,
  PRIMARY KEY (collection_id, item_id)
) WITHOUT ROWID, STRICT;
CREATE INDEX collections_of_item ON collection_items (item_id);
''';

const _version5 = '''
-- Pictures, kept exactly as they were imported (PN-DAT-019, PN-DAT-020), in
-- the encrypted database like everything else (PN-SEC-003, ADR-0009). A
-- picture block's payload names the picture it shows, so one picture can be
-- on several pages (PN-DAT-022). Large values are stored better with a rowid,
-- so this table has one.
CREATE TABLE attachments (
  id TEXT NOT NULL UNIQUE REFERENCES entities (id),
  media_type TEXT NOT NULL,
  width INTEGER NOT NULL,
  height INTEGER NOT NULL,
  added_at INTEGER NOT NULL,
  bytes BLOB NOT NULL
) STRICT;
''';

const _version6 = '''
-- The cover picture of a notebook or an entry, and which part of it shows,
-- from -1 (left or top) to 1 (PN-UI-018). Like a picture block, it names an
-- attachment without a foreign key: a restored note can have a picture that
-- was deleted for good here (PN-DAT-036).
ALTER TABLE notebooks ADD COLUMN cover TEXT;
ALTER TABLE notebooks ADD COLUMN cover_x REAL;
ALTER TABLE notebooks ADD COLUMN cover_y REAL;
ALTER TABLE entries ADD COLUMN cover TEXT;
ALTER TABLE entries ADD COLUMN cover_x REAL;
ALTER TABLE entries ADD COLUMN cover_y REAL;
''';

const _version7 = '''
-- Whether and where an entry asks for a mood, from the template it started
-- from (PN-UI-009). From this version on, a picture block can also have no
-- picture yet: a spot on a template that waits for one.
ALTER TABLE entries ADD COLUMN mood_spot TEXT NOT NULL DEFAULT 'tools';
''';

const _version8 = '''
-- The owner's own templates (PN-UI-009). Each has a page like an entry has, in
-- surfaces and blocks.
CREATE TABLE templates (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  name TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  mood_spot TEXT NOT NULL
) WITHOUT ROWID, STRICT;
''';

const _version9 = '''
-- Documents and their pages (PN-DOC-001, PN-DOC-002). Each page has what is on
-- it in surfaces and blocks, like an entry has. The place of a page orders it
-- in its document, smaller first. changed_at is when its title or what is on
-- it last changed, for the cards.
CREATE TABLE documents (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  title TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  notebook_id TEXT REFERENCES notebooks (id)
) WITHOUT ROWID, STRICT;
CREATE INDEX documents_in_notebook ON documents (notebook_id);

CREATE TABLE document_pages (
  id TEXT NOT NULL PRIMARY KEY REFERENCES entities (id),
  document_id TEXT NOT NULL REFERENCES documents (id),
  place REAL NOT NULL,
  title TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  changed_at INTEGER NOT NULL
) WITHOUT ROWID, STRICT;
CREATE INDEX pages_in_document ON document_pages (document_id, place, id);
''';
