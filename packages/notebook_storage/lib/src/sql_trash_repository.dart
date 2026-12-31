import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sql_collection_repository.dart';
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
      _collections = SqlCollectionRepository(database),
      _templates = SqlTemplateRepository(database);

  final SqlNotebookRepository _notebooks;
  final SqlJournalRepository _journal;
  final SqlCollectionRepository _collections;
  final SqlTemplateRepository _templates;

  static const _kinds = "('notebook', 'entry', 'collection', 'template')";

  static const _remindFact = 'trash_remind_at';

  @override
  Future<List<TrashedItem>> list() async {
    final rows = read('''
      SELECT e.id, e.type, e.trashed_at,
        (SELECT count(*) FROM entities w
         WHERE w.trashed_with = e.id AND w.state = 'trashed') AS with_count
      FROM entities e
      WHERE e.state = 'trashed' AND e.trashed_with IS NULL
        AND e.type IN $_kinds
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
    if (row['type'] == 'notebook') {
      final notebook = await _notebooks.find(id, includeTrashed: true);
      return notebook == null
          ? null
          : TrashedItem.notebook(
              notebook,
              trashedAt: at,
              entryCount: row['with_count'] as int,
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
  Future<void> trashNotebook(
    EntityId id, {
    Set<EntityId> entries = const {},
    DateTime? now,
  }) async => change(() {
    final notebook = '$id';
    final at = _at(now);
    if (!_trash(notebook, at, null)) return;
    for (final entry in entries) {
      // Only entries that are really in this notebook go with it.
      final isInside = read(
        'SELECT 1 FROM entries WHERE id = ? AND notebook_id = ?',
        ['$entry', notebook],
      ).isNotEmpty;
      if (isInside) _trash('$entry', at, notebook);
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
    // Notebooks first, so that the entries that went with them go too.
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
      _wentWith(id).forEach(_purgeEntry);
      // Its other entries stay, in no notebook.
      final kept = read('SELECT id FROM entries WHERE notebook_id = ?', [id]);
      write('UPDATE entries SET notebook_id = NULL WHERE notebook_id = ?', [
        id,
      ]);
      for (final row in kept) {
        noteChange(row['id'] as String);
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
