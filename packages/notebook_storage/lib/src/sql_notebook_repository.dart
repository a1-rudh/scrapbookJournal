import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'store.dart';

/// Keeps notebooks in the database.
final class SqlNotebookRepository extends Store implements NotebookRepository {
  SqlNotebookRepository(super.database);

  /// Notebooks in the trash are left out.
  @override
  Future<List<Notebook>> list({bool archived = false}) async => read(
    'SELECT n.* FROM notebooks n JOIN entities e ON e.id = n.id '
    "WHERE n.is_archived = ? AND e.state = 'active'",
    [archived ? 1 : 0],
  ).map(notebookFrom).toList()..sort(Notebook.compareForDashboard);

  /// Null for a notebook in the trash, unless [includeTrashed].
  @override
  Future<Notebook?> find(EntityId id, {bool includeTrashed = false}) async =>
      read(
        'SELECT n.* FROM notebooks n JOIN entities e ON e.id = n.id '
        "WHERE n.id = ? AND (e.state = 'active' OR ?)",
        ['$id', includeTrashed ? 1 : 0],
      ).map(notebookFrom).firstOrNull;

  @override
  Future<void> save(Notebook notebook) async => change(() {
    final id = '${notebook.id}';
    register(id, 'notebook');
    final isChanged = write(
      'INSERT INTO notebooks '
      '(id, name, created_at, is_pinned, is_archived, position, '
      'cover, cover_x, cover_y) '
      'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO UPDATE SET '
      'name = excluded.name, is_pinned = excluded.is_pinned, '
      'is_archived = excluded.is_archived, position = excluded.position, '
      'cover = excluded.cover, cover_x = excluded.cover_x, '
      'cover_y = excluded.cover_y '
      'WHERE (name, is_pinned, is_archived, position, cover, cover_x, '
      'cover_y) IS NOT (excluded.name, excluded.is_pinned, '
      'excluded.is_archived, excluded.position, excluded.cover, '
      'excluded.cover_x, excluded.cover_y)',
      [
        id,
        notebook.name,
        toMicros(notebook.createdAt),
        notebook.isPinned ? 1 : 0,
        notebook.isArchived ? 1 : 0,
        notebook.position,
        ...fromCover(notebook.cover),
      ],
    );
    if (isChanged) noteChange(id);
  });

  static Notebook notebookFrom(Row row) => Notebook(
    id: toId(row['id'])!,
    name: row['name'] as String,
    createdAt: fromMicros(row['created_at']),
    isPinned: row['is_pinned'] == 1,
    isArchived: row['is_archived'] == 1,
    position: (row['position'] as num?)?.toDouble(),
    cover: toCover(row),
  );
}
