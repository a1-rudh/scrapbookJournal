import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sql_collection_repository.dart';
import 'sql_document_repository.dart';
import 'sql_journal_repository.dart';
import 'sql_notebook_repository.dart';
import 'sql_template_repository.dart';
import 'store.dart';

/// Keeps the trash in the database. Trash only changes an entity's state
/// (PN-HIS-010), and each move counts as a change, so that a restored backup
/// doesn't bring back what was deleted after it was made.
final class SqlTrashRepository extends Store implements TrashRepository {
  SqlTrashRepository(super.database)
    : _notebooks = SqlNotebookRepository(database),
      _journal = SqlJournalRepository(database),
      _documents = SqlDocumentRepository(database),
      _collections = SqlCollectionRepository(database),
      _templates = SqlTemplateRepository(database);

  final SqlNotebookRepository _notebooks;
  final SqlJournalRepository _journal;
  final SqlDocumentRepository _documents;
  final SqlCollectionRepository _collections;
  final SqlTemplateRepository _templates;

  static const _kinds =
      "('notebook', 'entry', 'document', 'document_page', 'collection', "
      "'template')";

  static const _remindFact = 'trash_remind_at';

  @override
  Future<List<TrashedItem>> list() async {
    final rows = read('''
      SELECT e.id, e.type, e.trashed_at,
        (SELECT count(*) FROM entities w WHERE w.trashed_with = e.id
         AND w.state = 'trashed' AND w.type = 'entry') AS entry_count,
        (SELECT count(*) FROM entities w WHERE w.trashed_with = e.id
         AND w.state = 'trashed' AND w.type = 'document') AS document_count,
        (SELECT count(*) FROM document_pages p JOIN entities x ON x.id = p.id
         WHERE p.document_id = e.id AND x.state = 'active') AS page_count
      FROM entities e
      WHERE e.state = 'trashed' AND e.trashed_with IS NULL
        AND e.type IN $_kinds
        AND NOT EXISTS (SELECT 1 FROM document_pages p
          JOIN entities d ON d.id = p.document_id
          WHERE p.id = e.id AND d.state <> 'active')
      ORDER BY e.trashed_at DESC, e.id''');
    return [for (final row in rows) ?await _item(row)];
  }

  Future<TrashedItem?> _item(Row row) async {
    final id = toId(row['id'])!;
    final at = fromMicros(row['trashed_at'] ?? 0);
    if (row['type'] == 'collection') {
      final collection = await _collections.findAny(id);
      return collection == null
          ? null
          : TrashedItem.collection(collection, trashedAt: at);
    }
    if (row['type'] == 'template') {
      final template = await _templates.findAny(id);
      return template == null
          ? null
          : TrashedItem.template(template, trashedAt: at);
    }
    if (row['type'] == 'document') {
      final document = await _documents.find(id, includeTrashed: true);
      return document == null
          ? null
          : TrashedItem.document(
              document,
              trashedAt: at,
              pageCount: row['page_count'] as int,
            );
    }
    if (row['type'] == 'document_page') {
      final page = await _documents.findPage(id, includeTrashed: true);
      if (page == null) return null;
      final document = await _documents.find(page.documentId);
      return document == null
          ? null
          : TrashedItem.page(page, document: document, trashedAt: at);
    }
    if (row['type'] == 'notebook') {
      final notebook = await _notebooks.find(id, includeTrashed: true);
      return notebook == null
          ? null
          : TrashedItem.notebook(
              notebook,
              trashedAt: at,
              entryCount: row['entry_count'] as int,
              documentCount: row['document_count'] as int,
            );
    }
    final entry = await _journal.find(id, includeTrashed: true);
    return entry == null ? null : TrashedItem.entry(entry, trashedAt: at);
  }

  @override
  Future<void> trashEntry(EntityId id, {DateTime? now}) async => change(() {
    _trash('$id', _at(now), null);
  });

  @override
  Future<void> trashDocument(EntityId id, {DateTime? now}) async => change(() {
    // Its pages are only reached through it, so they go with it as they are
    // (PN-DOC-013).
    _trash('$id', _at(now), null);
  });

  @override
  Future<void> trashPage(EntityId id, {DateTime? now}) async => change(() {
    _trash('$id', _at(now), null);
  });

  @override
  Future<void> trashNotebook(
    EntityId id, {
    Set<EntityId> entries = const {},
    Set<EntityId> documents = const {},
    DateTime? now,
  }) async => change(() {
    final notebook = '$id';
    final at = _at(now);
    if (!_trash(notebook, at, null)) return;
    for (final (table, ids) in [
      ('entries', entries),
      ('documents', documents),
    ]) {
      for (final each in ids) {
        // Only what is really in this notebook goes with it.
        final isInside = read(
          'SELECT 1 FROM $table WHERE id = ? AND notebook_id = ?',
          ['$each', notebook],
        ).isNotEmpty;
        if (isInside) _trash('$each', at, notebook);
      }
    }
  });

  @override
  Future<void> trashCollection(EntityId id, {DateTime? now}) async =>
      change(() {
        _trash('$id', _at(now), null);
      });

  @override
  Future<void> trashTemplate(EntityId id, {DateTime? now}) async => change(() {
    _trash('$id', _at(now), null);
  });

  @override
  Future<void> restore(EntityId id) async => change(() {
    final ids = ['$id', ..._wentWith('$id')];
    for (final each in ids) {
      final isChanged = write(
        "UPDATE entities SET state = 'active', trashed_at = NULL, "
        "trashed_with = NULL WHERE id = ? AND state = 'trashed'",
        [each],
      );
      if (isChanged) noteChange(each);
    }
  });

  @override
  Future<void> deleteForever(EntityId id) async => change(() {
    _deleteForever('$id');
  });

  @override
  Future<void> empty() async => change(() {
    // Notebooks first, so that what went with them goes too.
    final ids = read(
      "SELECT id FROM entities WHERE state = 'trashed' "
      "ORDER BY type = 'notebook' DESC, id",
    );
    for (final row in ids) {
      _deleteForever(row['id'] as String);
    }
  });

  @override
  Future<bool> isReminderDue([DateTime? now]) async {
    final oldest =
        read(
              "SELECT min(trashed_at) AS oldest FROM entities "
              "WHERE state = 'trashed'",
            ).single['oldest']
            as int?;
    final notBefore =
        read('SELECT value FROM device_facts WHERE name = ?', [
              _remindFact,
            ]).firstOrNull?['value']
            as int?;
    return isTrashReminderDue(
      oldest: oldest == null ? null : fromMicros(oldest),
      notBefore: notBefore == null ? null : fromMicros(notBefore),
      now: (now ?? DateTime.now()).toUtc(),
    );
  }

  @override
  Future<void> remindLater([DateTime? now]) async => change(() {
    final later = (now ?? DateTime.now()).add(trashReminderAfter);
    write('INSERT OR REPLACE INTO device_facts (name, value) VALUES (?, ?)', [
      _remindFact,
      toMicros(later),
    ]);
  });

  static int _at(DateTime? now) => toMicros(now ?? DateTime.now());

  /// True if [id] was active and is now in the trash.
  bool _trash(String id, int at, String? withNotebook) {
    final isChanged = write(
      "UPDATE entities SET state = 'trashed', trashed_at = ?, "
      "trashed_with = ? WHERE id = ? AND state = 'active' "
      'AND type IN $_kinds',
      [at, withNotebook, id],
    );
    if (isChanged) noteChange(id);
    return isChanged;
  }

  List<String> _wentWith(String notebook) => [
    for (final row in read(
      "SELECT id FROM entities WHERE trashed_with = ? AND state = 'trashed'",
      [notebook],
    ))
      row['id'] as String,
  ];

  void _deleteForever(String id) {
    final type = read(
      "SELECT type FROM entities WHERE id = ? AND state = 'trashed'",
      [id],
    ).firstOrNull?['type'];
    if (type == 'entry') {
      _purgeEntry(id);
    } else if (type == 'document') {
      _purgeDocument(id);
    } else if (type == 'document_page') {
      _purgePage(id);
    } else if (type == 'collection') {
      // What it held stays where it is (PN-DAT-010).
      write('DELETE FROM collection_items WHERE collection_id = ?', [id]);
      write('DELETE FROM collections WHERE id = ?', [id]);
      _markPurged(id);
    } else if (type == 'template') {
      deletePage(id);
      write('DELETE FROM templates WHERE id = ?', [id]);
      _markPurged(id);
      _dropUnusedPictures();
    } else if (type == 'notebook') {
      _leaveCollections(id);
      _wentWith(id).forEach(_deleteForever);
      // The other things in it stay, in no notebook.
      for (final table in ['entries', 'documents']) {
        final kept = read('SELECT id FROM $table WHERE notebook_id = ?', [id]);
        write('UPDATE $table SET notebook_id = NULL WHERE notebook_id = ?', [
          id,
        ]);
        for (final row in kept) {
          noteChange(row['id'] as String);
        }
      }
      write('DELETE FROM notebooks WHERE id = ?', [id]);
      _markPurged(id);
      _dropUnusedPictures();
    }
  }

  /// Deletes the entry with its page. Only its id is kept.
  void _purgeEntry(String id) {
    deletePage(id);
    write('DELETE FROM entry_tags WHERE entry_id = ?', [id]);
    _leaveCollections(id);
    write('DELETE FROM entries WHERE id = ?', [id]);
    _markPurged(id);
    _dropUnusedPictures();
  }

  /// Deletes the document with all its pages, also those that were in the trash
  /// on their own. Only their ids are kept.
  void _purgeDocument(String id) {
    for (final row in read(
      'SELECT id FROM document_pages WHERE document_id = ?',
      [id],
    )) {
      _purgePage(row['id'] as String);
    }
    write('DELETE FROM documents WHERE id = ?', [id]);
    _markPurged(id);
  }

  /// Deletes a page of a document with all that is on it. Only its id is kept.
  void _purgePage(String id) {
    deletePage(id);
    write('DELETE FROM document_pages WHERE id = ?', [id]);
    _markPurged(id);
    _dropUnusedPictures();
  }

  /// Deletes the pictures that no page or cover shows any more, such as those
  /// of an entry deleted for good. A picture still used by anything, also
  /// something in the trash, is kept (PN-DAT-023, PN-DAT-024).
  void _dropUnusedPictures() {
    final unused = read(
      'SELECT id FROM attachments WHERE id NOT IN '
      "(SELECT json_extract(payload, '\$.picture') FROM blocks "
      "WHERE type = 'picture' AND json_extract(payload, '\$.picture') "
      'IS NOT NULL '
      'UNION ALL SELECT cover FROM notebooks WHERE cover IS NOT NULL '
      'UNION ALL SELECT cover FROM entries WHERE cover IS NOT NULL)',
    );
    for (final row in unused) {
      final id = row['id'] as String;
      write('DELETE FROM attachments WHERE id = ?', [id]);
      _markPurged(id);
    }
  }

  /// Takes something deleted for good out of its collections, which count as
  /// changed.
  void _leaveCollections(String item) {
    final collections = read(
      'SELECT collection_id FROM collection_items WHERE item_id = ?',
      [item],
    );
    write('DELETE FROM collection_items WHERE item_id = ?', [item]);
    for (final row in collections) {
      noteChange(row['collection_id'] as String);
    }
  }

  void _markPurged(String id) {
    write(
      "UPDATE entities SET state = 'purged', trashed_at = NULL, "
      'trashed_with = NULL WHERE id = ?',
      [id],
    );
    noteChange(id);
  }
}
