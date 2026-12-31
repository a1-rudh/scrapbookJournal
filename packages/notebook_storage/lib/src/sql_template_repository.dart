import 'dart:convert';

import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'sql_page_repository.dart';
import 'store.dart';

/// Keeps the owner's templates in the database. A template has a page of its
/// own, stored like the page of an entry (ADR-0005).
final class SqlTemplateRepository extends Store implements TemplateRepository {
  SqlTemplateRepository(super.database) : _pages = SqlPageRepository(database);

  final SqlPageRepository _pages;

  /// Only templates that aren't in the trash.
  static const _active =
      "EXISTS (SELECT 1 FROM entities x WHERE x.id = t.id AND x.state = 'active')";

  @override
  Future<List<OwnTemplate>> list() async => [
    for (final row in read(
      'SELECT t.* FROM templates t WHERE $_active '
      'ORDER BY t.name COLLATE NOCASE, t.id',
    ))
      _template(row),
  ];

  @override
  Future<OwnTemplate?> find(EntityId id) async => read(
    'SELECT t.* FROM templates t WHERE t.id = ? AND $_active',
    ['$id'],
  ).map(_template).firstOrNull;

  /// Like [find], but also finds a template in the trash. For the trash.
  Future<OwnTemplate?> findAny(EntityId id) async => read(
    'SELECT t.* FROM templates t WHERE t.id = ?',
    ['$id'],
  ).map(_template).firstOrNull;

  @override
  Future<void> save(OwnTemplate template) async => change(() {
    final id = '${template.id}';
    register(id, 'template');
    var isChanged = write(
      'INSERT INTO templates (id, name, created_at, mood_spot) '
      'VALUES (?, ?, ?, ?) '
      'ON CONFLICT DO UPDATE SET name = excluded.name, '
      'mood_spot = excluded.mood_spot '
      'WHERE (name, mood_spot) IS NOT (excluded.name, excluded.mood_spot)',
      [id, template.name, toMicros(template.createdAt), template.moodSpot.name],
    );
    final before = _textOf(id);
    if (before != template.startText ||
        _pages.readLayout(id) != template.page) {
      // A new page rather than a changed one, since a plain page can take the
      // place of a scrapbook page.
      deletePage(id);
      saveText(id, template.startText);
      _pages.writeLayout(id, template.page);
      isChanged = true;
    }
    if (isChanged) noteChange(id);
  });

  /// Null if there is no page yet.
  String? _textOf(Object? id) {
    final payload =
        read(
              'SELECT b.payload FROM surfaces s '
              'JOIN blocks b ON b.surface_id = s.id '
              "WHERE s.owner_id = ? AND b.type = 'text'",
              [id],
            ).firstOrNull?['payload']
            as String?;
    if (payload == null) return null;
    final content = jsonDecode(payload) as Map<String, Object?>;
    return content['text'] as String? ?? '';
  }

  OwnTemplate _template(Row row) => OwnTemplate(
    id: toId(row['id'])!,
    name: row['name'] as String,
    createdAt: fromMicros(row['created_at']),
    moodSpot: MoodSpot.values.asNameMap()[row['mood_spot']] ?? MoodSpot.tools,
    startText: _textOf(row['id']) ?? '',
    page: _pages.readLayout(row['id'] as String),
  );
}
