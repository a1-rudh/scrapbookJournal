import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'store.dart';

/// Keeps notebooks in the database.
final class SqlNotebookRepository extends Store implements NotebookRepository {
  SqlNotebookRepository(super.database);

  @override
  Future<List<Notebook>> list({bool archived = false}) async => read(
    'SELECT * FROM notebooks WHERE is_archived = ?',
    [archived ? 1 : 0],
  ).map(_notebook).toList()..sort(Notebook.compareForDashboard);

  @override
  Future<Notebook?> find(EntityId id) async => read(
    'SELECT * FROM notebooks WHERE id = ?',
    ['$id'],
  ).map(_notebook).firstOrNull;

  @override
  Future<void> save(Notebook notebook) async => change(() {
    final id = '${notebook.id}';
    register(id, 'notebook');
    final isChanged = write(
      'INSERT INTO notebooks (id, name, created_at, is_pinned, is_archived) '
      'VALUES (?, ?, ?, ?, ?) ON CONFLICT DO UPDATE SET '
      'name = excluded.name, is_pinned = excluded.is_pinned, '
      'is_archived = excluded.is_archived '
      'WHERE (name, is_pinned, is_archived) IS NOT '
      '(excluded.name, excluded.is_pinned, excluded.is_archived)',
      [
        id,
        notebook.name,
        toMicros(notebook.createdAt),
        notebook.isPinned ? 1 : 0,
        notebook.isArchived ? 1 : 0,
      ],
    );
    if (isChanged) noteChange(id);
  });

  static Notebook _notebook(Row row) => Notebook(
    id: toId(row['id'])!,
    name: row['name'] as String,
    createdAt: fromMicros(row['created_at']),
    isPinned: row['is_pinned'] == 1,
    isArchived: row['is_archived'] == 1,
  );
}
