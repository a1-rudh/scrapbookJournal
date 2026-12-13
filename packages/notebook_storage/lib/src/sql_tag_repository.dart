import 'package:notebook_core/notebook_core.dart';

import 'store.dart';

/// Keeps tags in the database.
final class SqlTagRepository extends Store implements TagRepository {
  SqlTagRepository(super.database);

  @override
  Future<List<Tag>> list() async => [
    for (final row in read('SELECT * FROM tags'))
      Tag(id: toId(row['id'])!, name: row['name'] as String),
  ]..sort(Tag.compareByName);

  @override
  Future<void> save(Tag tag) async => change(() {
    final id = '${tag.id}';
    register(id, 'tag');
    final isChanged = write(
      'INSERT INTO tags (id, name) VALUES (?, ?) ON CONFLICT DO UPDATE '
      'SET name = excluded.name WHERE name IS NOT excluded.name',
      [id, tag.name],
    );
    if (isChanged) noteChange(id);
  });
}
