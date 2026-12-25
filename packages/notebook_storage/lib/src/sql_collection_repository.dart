import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sql_journal_repository.dart';
import 'sql_notebook_repository.dart';
import 'store.dart';

/// Keeps collections in the database. What a collection holds is part of it,
/// so joining or leaving a collection counts as a change to the collection.
final class SqlCollectionRepository extends Store
    implements CollectionRepository {
  SqlCollectionRepository(super.database)
    : _journal = SqlJournalRepository(database);

  final SqlJournalRepository _journal;

  /// Only collections that aren't in the trash.
  static const _active =
      "EXISTS (SELECT 1 FROM entities x WHERE x.id = c.id AND x.state = 'active')";

  static String _openedFact(String id) => 'collection_opened:$id';

  @override
  Future<List<Collection>> list() async => read(
    'SELECT c.* FROM collections c WHERE $_active ORDER BY c.name, c.id',
  ).map(_collection).toList();

  @override
  Future<List<Collection>> recent() async {
    // The latest change to the collection, to what it holds, or to the
    // writing of the entries it holds; or when it was opened here.
    final rows = read('''
      SELECT c.*, max(
        coalesce((SELECT value FROM device_facts WHERE name =
          'collection_opened:' || c.id), 0),
        coalesce((SELECT max(ch.changed_at) FROM changes ch
          WHERE ch.entity_id = c.id
            OR ch.entity_id IN (SELECT item_id FROM collection_items
                                WHERE collection_id = c.id)
            OR ch.entity_id IN (
              SELECT b.id FROM blocks b JOIN surfaces s ON s.id = b.surface_id
              JOIN collection_items ci ON ci.item_id = s.owner_id
              WHERE ci.collection_id = c.id)), 0)
      ) AS recent
      FROM collections c WHERE $_active
      ORDER BY recent DESC, c.name, c.id''');
    return rows.map(_collection).toList();
  }

  @override
  Future<Collection?> find(EntityId id) async => read(
    'SELECT c.* FROM collections c WHERE c.id = ? AND $_active',
    ['$id'],
  ).map(_collection).firstOrNull;

  /// Like [find], but also finds a collection in the trash. For the trash.
  Future<Collection?> findAny(EntityId id) async => read(
    'SELECT c.* FROM collections c WHERE c.id = ?',
    ['$id'],
  ).map(_collection).firstOrNull;

  @override
  Future<void> save(Collection collection) async => change(() {
    final id = '${collection.id}';
    register(id, 'collection');
    final isChanged = write(
      'INSERT INTO collections (id, name, created_at) VALUES (?, ?, ?) '
      'ON CONFLICT DO UPDATE SET name = excluded.name '
      'WHERE name IS NOT excluded.name',
      [id, collection.name, toMicros(collection.createdAt)],
    );
    if (isChanged) noteChange(id);
  });

  @override
  Future<Set<EntityId>> collectionsOf(EntityId item) async => {
    for (final row in read(
      'SELECT ci.collection_id AS id FROM collection_items ci '
      'JOIN collections c ON c.id = ci.collection_id '
      'WHERE ci.item_id = ? AND $_active',
      ['$item'],
    ))
      toId(row['id'])!,
  };

  @override
  Future<void> setCollectionsOf(
    EntityId item,
    Set<EntityId> collections,
  ) async => change(() {
    final id = '$item';
    final wanted = {for (final each in collections) '$each'};
    final now = toMicros(DateTime.now());
    // Collections in the trash keep what they held, for when they come back.
    final before = {
      for (final row in read(
        'SELECT ci.collection_id FROM collection_items ci '
        'JOIN collections c ON c.id = ci.collection_id '
        'WHERE ci.item_id = ? AND $_active',
        [id],
      ))
        row['collection_id'] as String,
    };
    for (final left in before.difference(wanted)) {
      write(
        'DELETE FROM collection_items WHERE collection_id = ? AND item_id = ?',
        [left, id],
      );
      noteChange(left);
    }
    for (final joined in wanted.difference(before)) {
      final exists = read(
        'SELECT 1 FROM collections c WHERE c.id = ? AND $_active',
        [joined],
      ).isNotEmpty;
      if (!exists) continue;
      write(
        'INSERT INTO collection_items (collection_id, item_id, added_at) '
        'VALUES (?, ?, ?)',
        [joined, id, now],
      );
      noteChange(joined);
    }
  });

  @override
  Future<Set<EntityId>> filed() async => {
    for (final row in read(
      'SELECT DISTINCT ci.item_id FROM collection_items ci '
      'JOIN collections c ON c.id = ci.collection_id WHERE $_active',
    ))
      toId(row['item_id'])!,
  };

  @override
  Future<List<Notebook>> notebooksIn(EntityId collection) async =>
      read(
        'SELECT n.* FROM notebooks n '
        'JOIN collection_items ci ON ci.item_id = n.id '
        'JOIN entities x ON x.id = n.id '
        "WHERE ci.collection_id = ? AND x.state = 'active' AND n.is_archived = 0",
        ['$collection'],
      ).map(SqlNotebookRepository.notebookFrom).toList()..sort(
        Notebook.compareForDashboard,
      );

  @override
  Future<List<JournalEntry>> entriesIn(EntityId collection) =>
      _journal.inCollection(collection);

  @override
  Future<void> markOpened(EntityId collection, [DateTime? now]) async =>
      change(() {
        write(
          'INSERT OR REPLACE INTO device_facts (name, value) VALUES (?, ?)',
          [_openedFact('$collection'), toMicros(now ?? DateTime.now())],
        );
      });

  static Collection _collection(Row row) => Collection(
    id: toId(row['id'])!,
    name: row['name'] as String,
    createdAt: fromMicros(row['created_at']),
  );
}
