import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

/// What a restore did.
typedef MergeResult = ({
  int addedEntries,
  int updatedEntries,
  int addedNotebooks,
  int addedDocuments,
});

/// Adds everything in the attached database `other` to [database].
///
/// Things are the same if they have the same id (PN-DAT-001). The one that
/// changed last is kept. An entry, a template or a page of a document counts
/// as one thing together with what is on it, so the writing of one copy never
/// ends up under the title of the other. A document is a thing apart from its
/// pages, so that two pages written on two devices are both kept.
///
/// Call it in a transaction.
MergeResult mergeOther(Database database) {
  _findSameTags(database);
  database
    // An entry may point to a notebook that was deleted for good here. That
    // is sorted out at the end.
    ..execute('PRAGMA defer_foreign_keys = ON')
    ..execute('DROP TABLE IF EXISTS temp.incoming')
    ..execute('DROP TABLE IF EXISTS temp.incoming_parts')
    ..execute('DROP TABLE IF EXISTS temp.old_parts')
    // The notebooks, tags, entries and so on to take from the other database.
    ..execute('''
      CREATE TEMP TABLE incoming AS
      SELECT theirs.id, theirs.type, ours.id IS NULL AS is_new
      FROM (${_things('other')}) theirs
      LEFT JOIN (${_things('main')}) ours ON ours.id = theirs.id
      WHERE theirs.id NOT IN (SELECT theirs FROM temp.same_tags)
        AND (ours.id IS NULL OR theirs.changed_at > ours.changed_at)''');
  _keepDocumentsWithPages(database);
  database
    ..execute('''
      CREATE TEMP TABLE incoming_parts AS
      SELECT part FROM (${_parts('other')})
      WHERE id IN (SELECT id FROM temp.incoming)''')
    ..execute('''
      CREATE TEMP TABLE old_parts AS
      SELECT part FROM (${_parts('main')})
      WHERE id IN (SELECT id FROM temp.incoming
                   WHERE type IN ('entry', 'template', 'document',
                                  'document_page'))''')
    // Clear the older copies of what has a page, and of documents.
    ..execute('DELETE FROM main.blocks WHERE id IN temp.old_parts')
    ..execute('DELETE FROM main.surfaces WHERE id IN temp.old_parts')
    ..execute('DELETE FROM main.entry_tags WHERE entry_id IN temp.old_parts')
    ..execute('DELETE FROM main.entries WHERE id IN temp.old_parts')
    ..execute('DELETE FROM main.templates WHERE id IN temp.old_parts')
    ..execute('DELETE FROM main.document_pages WHERE id IN temp.old_parts')
    ..execute('DELETE FROM main.documents WHERE id IN temp.old_parts')
    ..execute('''
      DELETE FROM main.changes
      WHERE entity_id IN temp.old_parts OR entity_id IN temp.incoming_parts''')
    ..execute('''
      DELETE FROM main.entities WHERE id IN temp.old_parts
        AND id NOT IN temp.incoming_parts''')
    // Add the newer ones.
    ..execute('''
      INSERT INTO main.entities
        (id, type, state, version, trashed_at, trashed_with)
      SELECT id, type, state, version, trashed_at, trashed_with
      FROM other.entities
      WHERE id IN temp.incoming_parts
      ON CONFLICT DO UPDATE SET state = excluded.state,
        version = max(version, excluded.version),
        trashed_at = excluded.trashed_at,
        trashed_with = excluded.trashed_with''')
    ..execute('''
      INSERT INTO main.notebooks
        (id, name, created_at, is_pinned, is_archived, position,
         cover, cover_x, cover_y)
      SELECT id, name, created_at, is_pinned, is_archived, position,
        cover, cover_x, cover_y
      FROM other.notebooks WHERE id IN temp.incoming_parts
      ON CONFLICT DO UPDATE SET name = excluded.name,
        is_pinned = excluded.is_pinned, is_archived = excluded.is_archived,
        position = excluded.position, cover = excluded.cover,
        cover_x = excluded.cover_x, cover_y = excluded.cover_y''')
    // A collection comes with what it holds, which replaces what it held here.
    ..execute('''
      INSERT INTO main.collections (id, name, created_at)
      SELECT id, name, created_at
      FROM other.collections WHERE id IN temp.incoming_parts
      ON CONFLICT DO UPDATE SET name = excluded.name''')
    ..execute('''
      DELETE FROM main.collection_items
      WHERE collection_id IN temp.incoming_parts''')
    ..execute('''
      INSERT INTO main.tags (id, name)
      SELECT id, name FROM other.tags WHERE id IN temp.incoming_parts
      ON CONFLICT DO UPDATE SET name = excluded.name''');
  for (final table in [
    'entries',
    'templates',
    'documents',
    'document_pages',
    'surfaces',
    'blocks',
  ]) {
    _copy(database, table, 'WHERE id IN temp.incoming_parts');
  }
  _addPictures(database);
  database
    ..execute('''
      INSERT OR IGNORE INTO main.entry_tags (entry_id, tag_id, position)
      SELECT entry_id, coalesce(ours, tag_id), position
      FROM other.entry_tags LEFT JOIN temp.same_tags ON theirs = tag_id
      WHERE entry_id IN temp.incoming_parts
      ORDER BY entry_id, position''')
    ..execute('''
      INSERT OR IGNORE INTO main.collection_items
        (collection_id, item_id, added_at)
      SELECT collection_id, item_id, added_at FROM other.collection_items
      WHERE collection_id IN temp.incoming_parts
        AND collection_id IN (SELECT id FROM main.collections)
        AND item_id IN (SELECT id FROM main.entities)''')
    // Keep the moment of each change, so that the last one also wins next time.
    ..execute('''
      INSERT INTO main.changes (entity_id, version, changed_at)
      SELECT e.id, e.version, c.changed_at
      FROM other.changes c JOIN main.entities e ON e.id = c.entity_id
      WHERE c.entity_id IN temp.incoming_parts
      ORDER BY c.number''')
    // A notebook deleted for good on the other device goes here too. Entries
    // and documents that were in a deleted notebook stay, in no notebook.
    // So does a collection, and what was deleted for good leaves its
    // collections.
    ..execute('''
      DELETE FROM main.collection_items
      WHERE collection_id IN (SELECT id FROM main.entities
                              WHERE state = 'purged')
        OR item_id IN (SELECT id FROM main.entities WHERE state = 'purged')''')
    ..execute('''
      DELETE FROM main.collections WHERE id IN
        (SELECT id FROM main.entities WHERE state = 'purged')''')
    ..execute('''
      DELETE FROM main.notebooks WHERE id IN
        (SELECT id FROM main.entities WHERE state = 'purged')''')
    ..execute('''
      UPDATE main.entries SET notebook_id = NULL
      WHERE notebook_id NOT IN (SELECT id FROM main.notebooks)''')
    ..execute('''
      UPDATE main.documents SET notebook_id = NULL
      WHERE notebook_id NOT IN (SELECT id FROM main.notebooks)''');

  int count(String type, {required bool isNew}) =>
      database
              .select(
                'SELECT count(*) FROM temp.incoming i '
                'JOIN main.entities e ON e.id = i.id '
                "WHERE i.type = ? AND i.is_new = ? AND e.state <> 'purged'",
                [type, isNew ? 1 : 0],
              )
              .single
              .values
              .single!
          as int;
  return (
    addedEntries: count('entry', isNew: true),
    updatedEntries: count('entry', isNew: false),
    addedNotebooks: count('notebook', isNew: true),
    addedDocuments: count('document', isNew: true),
  );
}

/// A document can be deleted for good on one device after which, unknown to
/// it, one of its pages is written in on the other. That page is the latest
/// change, so it is kept, and a page can't be without its document. So the
/// document stays, or comes back, with just such pages.
///
/// It changes `temp.incoming`.
void _keepDocumentsWithPages(Database database) => database
  // Deleted there, but a page here is newer.
  ..execute('''
    DELETE FROM temp.incoming
    WHERE id IN (SELECT id FROM other.entities WHERE state = 'purged')
      AND id IN (SELECT document_id FROM main.document_pages
                 WHERE id NOT IN (SELECT id FROM temp.incoming))''')
  // Deleted here, but a page there is newer.
  ..execute('''
    INSERT INTO temp.incoming (id, type, is_new)
    SELECT d.id, 'document', 1 FROM other.documents d
    WHERE d.id IN (SELECT id FROM main.entities WHERE state = 'purged')
      AND d.id NOT IN (SELECT id FROM temp.incoming)
      AND d.id IN (SELECT document_id FROM other.document_pages
                   WHERE id IN (SELECT id FROM temp.incoming))''');

/// Makes [database] hold exactly the notes in the attached database `other`.
///
/// Call it in a transaction.
void replaceWithOther(Database database) {
  for (final table in _noteTables.reversed) {
    database.execute('DELETE FROM main.$table');
  }
  for (final table in _noteTables) {
    _copy(database, table);
  }
}

/// Adds the pictures that are only in `other`. A picture never changes, so one
/// that is here already is the same. One deleted for good here stays deleted
/// (PN-DAT-036).
void _addPictures(Database database) => database
  ..execute('DROP TABLE IF EXISTS temp.new_pictures')
  ..execute('''
    CREATE TEMP TABLE new_pictures AS
    SELECT e.id FROM other.entities e JOIN other.attachments a ON a.id = e.id
    WHERE e.state = 'active' AND e.id NOT IN (SELECT id FROM main.entities)''')
  ..execute('''
    INSERT INTO main.entities (id, type, state, version)
    SELECT id, type, state, version FROM other.entities
    WHERE id IN temp.new_pictures''')
  ..execute('''
    INSERT INTO main.attachments
      (id, media_type, width, height, added_at, bytes)
    SELECT id, media_type, width, height, added_at, bytes
    FROM other.attachments WHERE id IN temp.new_pictures''')
  ..execute('''
    INSERT INTO main.changes (entity_id, version, changed_at)
    SELECT entity_id, version, changed_at FROM other.changes
    WHERE entity_id IN temp.new_pictures''');

/// Every table except `device_facts`. Each comes after the tables it points
/// to. Add new tables here, and to [mergeOther].
const _noteTables = [
  'entities',
  'attachments',
  'notebooks',
  'tags',
  'entries',
  'entry_tags',
  'collections',
  'collection_items',
  'templates',
  'documents',
  'document_pages',
  'surfaces',
  'blocks',
  'changes',
];

void _copy(Database database, String table, [String where = '']) => database
    .execute('INSERT INTO main.$table SELECT * FROM other.$table $where');

/// Finds tags with the same name but another id, because they were made on two
/// devices. The user means one tag, so it keeps the id it has here.
void _findSameTags(Database database) {
  database
    ..execute('DROP TABLE IF EXISTS temp.same_tags')
    ..execute(
      'CREATE TEMP TABLE same_tags (theirs TEXT PRIMARY KEY, ours TEXT)',
    );
  String key(Row row) => Tag.cleanName(row['name'] as String).toLowerCase();
  final ours = {
    for (final row in database.select('SELECT id, name FROM main.tags'))
      key(row): row['id'],
  };
  final theirs = database.select(
    'SELECT id, name FROM other.tags WHERE id NOT IN (SELECT id FROM main.tags)',
  );
  for (final row in theirs) {
    if (ours[key(row)] case final id?) {
      database.execute('INSERT INTO temp.same_tags VALUES (?, ?)', [
        row['id'],
        id,
      ]);
    }
  }
}

/// The notebooks, tags, entries, documents and so on in [from], and when each
/// last changed.
String _things(String from) =>
    '''
  SELECT e.id, e.type, max(coalesce(c.changed_at, 0)) AS changed_at
  FROM (${_parts(from)}) p
  JOIN $from.entities e ON e.id = p.id
  LEFT JOIN $from.changes c ON c.entity_id = p.part
  GROUP BY e.id''';

/// Each thing in [from] with the ids of all it is made of, its own included.
/// Something deleted for good is only its id, so that the delete is passed on
/// like any other change.
String _parts(String from) =>
    '''
  SELECT id, id AS part FROM $from.notebooks
  UNION ALL SELECT id, id FROM $from.tags
  UNION ALL SELECT id, id FROM $from.entries
  UNION ALL SELECT id, id FROM $from.collections
  UNION ALL SELECT id, id FROM $from.templates
  UNION ALL SELECT id, id FROM $from.documents
  UNION ALL SELECT id, id FROM $from.document_pages
  UNION ALL SELECT id, id FROM $from.entities
  WHERE state = 'purged' AND type IN ('notebook', 'entry', 'collection',
    'template', 'document', 'document_page')
  UNION ALL SELECT owner_id, id FROM $from.surfaces
  UNION ALL SELECT s.owner_id, b.id
  FROM $from.surfaces s JOIN $from.blocks b ON b.surface_id = s.id''';
