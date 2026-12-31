import 'dart:convert';

import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'store.dart';

/// Keeps journal entries in the database.
///
/// The writing of an entry is one text block on the entry's page, ready for
/// pictures and drawings to join it (ADR-0005).
final class SqlJournalRepository extends Store implements JournalRepository {
  SqlJournalRepository(super.database);

  /// Entries in the trash are left out. An entry whose notebook is in the
  /// trash counts as being in no notebook (PN-DAT-009).
  @override
  Future<List<JournalEntry>> page({
    required int limit,
    JournalEntry? after,
    EntityId? notebookId,
    bool onlyUnfiled = false,
    bool outsideCollections = false,
  }) async {
    // The same order as JournalEntry.compareNewestFirst.
    const order = 'date DESC, created_at DESC, id';
    final where = [
      "EXISTS (SELECT 1 FROM entities x WHERE x.id = entries.id "
          "AND x.state = 'active')",
      if (notebookId != null) 'notebook_id = :notebook',
      if (onlyUnfiled)
        'notebook_id IS NULL OR NOT EXISTS (SELECT 1 FROM entities n '
            "WHERE n.id = notebook_id AND n.state = 'active')",
      if (outsideCollections)
        'NOT EXISTS (SELECT 1 FROM collection_items ci '
            'JOIN entities c ON c.id = ci.collection_id '
            "WHERE ci.item_id = entries.id AND c.state = 'active')",
      if (after != null)
        'date <= :date AND (date < :date OR created_at < :created '
            'OR (created_at = :created AND id > :id))',
    ].map((condition) => '($condition)').join(' AND ');
    return _read(
      'SELECT * FROM entries WHERE $where ORDER BY $order LIMIT :limit',
      {
        ':limit': limit,
        if (notebookId != null) ':notebook': '$notebookId',
        if (after != null) ...{
          ':date': '${after.date}',
          ':created': toMicros(after.createdAt),
          ':id': '${after.id}',
        },
      },
    );
  }

  /// Null for an entry in the trash, unless [includeTrashed].
  @override
  Future<JournalEntry?> find(
    EntityId id, {
    bool includeTrashed = false,
  }) async => _read(
    'SELECT * FROM entries WHERE id = :id AND (:trashed OR EXISTS '
    "(SELECT 1 FROM entities x WHERE x.id = entries.id AND x.state = 'active'))",
    {':id': '$id', ':trashed': includeTrashed ? 1 : 0},
  ).firstOrNull;

  /// The entries in [collection] that aren't in the trash, newest first.
  Future<List<JournalEntry>> inCollection(EntityId collection) async => _read(
    'SELECT entries.* FROM entries '
    'JOIN collection_items ci ON ci.item_id = entries.id '
    'JOIN entities x ON x.id = entries.id '
    "WHERE ci.collection_id = :collection AND x.state = 'active'",
    {':collection': '$collection'},
  );

  @override
  Future<int> lastPostItNumber() async =>
      read('SELECT max(post_it_number) AS last FROM entries').single['last']
          as int? ??
      0;

  @override
  Future<void> save(JournalEntry entry) async => change(() {
    final id = '${entry.id}';
    register(id, 'entry');
    var isChanged = write(
      'INSERT INTO entries (id, title, date, created_at, notebook_id, mood, '
      'up_to, post_it_number, cover, cover_x, cover_y, mood_spot) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT DO UPDATE SET title = excluded.title, '
      'date = excluded.date, notebook_id = excluded.notebook_id, '
      'mood = excluded.mood, up_to = excluded.up_to, '
      'cover = excluded.cover, cover_x = excluded.cover_x, '
      'cover_y = excluded.cover_y '
      'WHERE (title, date, notebook_id, mood, up_to, cover, cover_x, cover_y) '
      'IS NOT (excluded.title, excluded.date, excluded.notebook_id, '
      'excluded.mood, excluded.up_to, excluded.cover, excluded.cover_x, '
      'excluded.cover_y)',
      [
        id,
        entry.title,
        '${entry.date}',
        toMicros(entry.createdAt),
        entry.notebookId?.toString(),
        entry.mood?.name,
        entry.upTo,
        entry.postItNumber,
        ...fromCover(entry.cover),
        entry.moodSpot.name,
      ],
    );
    if (_saveTags(id, entry.tagIds)) isChanged = true;
    if (isChanged) noteChange(id);
    _saveText(id, entry.text);
  });

  /// True means the tags are different from before.
  bool _saveTags(String entryId, Set<EntityId> tagIds) {
    final before = _tags(entryId).map((id) => '$id').join(' ');
    if (before == tagIds.join(' ')) return false;
    write('DELETE FROM entry_tags WHERE entry_id = ?', [entryId]);
    for (final (position, tagId) in tagIds.indexed) {
      write(
        'INSERT INTO entry_tags (entry_id, tag_id, position) VALUES (?, ?, ?)',
        [entryId, '$tagId', position],
      );
    }
    return true;
  }

  Set<EntityId> _tags(Object? entryId) => {
    for (final row in read(
      'SELECT tag_id FROM entry_tags WHERE entry_id = ? ORDER BY position',
      [entryId],
    ))
      toId(row['tag_id'])!,
  };

  void _saveText(String entryId, String text) {
    final payload = jsonEncode({'text': text});
    final block = read(
      'SELECT b.id FROM surfaces s JOIN blocks b ON b.surface_id = s.id '
      "WHERE s.owner_id = ? AND b.type = 'text'",
      [entryId],
    ).firstOrNull;
    if (block != null) {
      final id = block['id'] as String;
      // Only the text: the page keeps the writing's look and name there too.
      final isChanged = write(
        "UPDATE blocks SET payload = json_set(payload, '\$.text', ?) "
        "WHERE id = ? AND json_extract(payload, '\$.text') IS NOT ?",
        [text, id, text],
      );
      if (isChanged) noteChange(id);
      return;
    }
    final surfaceId = '${EntityId.generate()}';
    final blockId = '${EntityId.generate()}';
    register(surfaceId, 'surface');
    write(
      'INSERT INTO surfaces (id, owner_id, layout_mode) '
      "VALUES (?, ?, 'paginated')",
      [surfaceId, entryId],
    );
    noteChange(surfaceId);
    register(blockId, 'block');
    write(
      'INSERT INTO blocks (id, surface_id, reading_order, type, '
      "payload_version, payload) VALUES (?, ?, 'a', 'text', 1, ?)",
      [blockId, surfaceId, payload],
    );
    noteChange(blockId);
  }

  List<JournalEntry> _read(String entries, Map<String, Object?> values) {
    // Choosing the entries first lets SQLite use an index. Otherwise it goes
    // through every block there is.
    final rows = readNamed('''
      SELECT e.*, b.payload FROM ($entries) e
      LEFT JOIN surfaces s ON s.owner_id = e.id
      LEFT JOIN blocks b ON b.surface_id = s.id AND b.type = 'text'
      ORDER BY e.date DESC, e.created_at DESC, e.id''', values);
    // The tags of all of them in one go. Asking once per entry made reading
    // 1,000 entries slow enough to stutter on a phone (ADR-0002).
    final tags = <Object?, Set<EntityId>>{};
    for (final row in read(
      'SELECT entry_id, tag_id FROM entry_tags '
      'WHERE entry_id IN (SELECT value FROM json_each(?)) '
      'ORDER BY entry_id, position',
      [
        jsonEncode([for (final row in rows) row['id']]),
      ],
    )) {
      (tags[row['entry_id']] ??= {}).add(toId(row['tag_id'])!);
    }
    return [for (final row in rows) _entry(row, tags[row['id']] ?? const {})];
  }

  JournalEntry _entry(Row row, Set<EntityId> tagIds) {
    final payload = row['payload'] as String?;
    final content = payload == null
        ? const <String, Object?>{}
        : jsonDecode(payload) as Map<String, Object?>;
    return JournalEntry(
      id: toId(row['id'])!,
      title: row['title'] as String,
      text: content['text'] as String? ?? '',
      date: _date(row['date'] as String),
      createdAt: fromMicros(row['created_at']),
      notebookId: toId(row['notebook_id']),
      mood: Mood.values.asNameMap()[row['mood']],
      upTo: row['up_to'] as String,
      tagIds: Set.unmodifiable(tagIds),
      postItNumber: row['post_it_number'] as int?,
      cover: toCover(row),
      moodSpot: MoodSpot.values.asNameMap()[row['mood_spot']] ?? MoodSpot.tools,
    );
  }

  /// Reads a date such as 2026-12-13.
  static JournalDate _date(String text) {
    final [year, month, day] = text.split('-').map(int.parse).toList();
    return JournalDate(year, month, day);
  }
}
