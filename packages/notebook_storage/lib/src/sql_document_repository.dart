import 'dart:convert';

import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'store.dart';

/// Keeps documents and their pages in the database.
///
/// Each page is something of its own, with a surface and blocks like an entry
/// (ADR-0005). So two pages changed on two devices don't get in each other's
/// way, and a page keeps its id in another document (PN-DOC-008).
final class SqlDocumentRepository extends Store implements DocumentRepository {
  SqlDocumentRepository(super.database);

  static String _isActive(String id) =>
      "EXISTS (SELECT 1 FROM entities x WHERE x.id = $id AND x.state = 'active')";

  @override
  Future<List<DocumentSummary>> list({
    EntityId? notebookId,
    bool onlyUnfiled = false,
  }) async {
    final where = [
      _isActive('d.id'),
      if (notebookId != null) 'd.notebook_id = :notebook',
      if (onlyUnfiled)
        '(d.notebook_id IS NULL OR NOT ${_isActive('d.notebook_id')})',
    ].join(' AND ');
    final documents = readNamed('SELECT d.* FROM documents d WHERE $where', {
      if (notebookId != null) ':notebook': '$notebookId',
    });
    // The pages of all of them in one go, without what is on them.
    final pages = <String, List<DocumentPage>>{};
    for (final row in read(
      'SELECT p.* FROM document_pages p '
      'WHERE p.document_id IN (SELECT value FROM json_each(?)) '
      'AND ${_isActive('p.id')} ORDER BY p.document_id, p.place, p.id',
      [
        jsonEncode([for (final row in documents) row['id']]),
      ],
    )) {
      (pages[row['document_id'] as String] ??= []).add(_page(row));
    }
    return [
      for (final row in documents)
        _summary(_document(row), pages[row['id']] ?? const []),
    ]..sort((a, b) {
      final byChange = b.changedAt.compareTo(a.changedAt);
      return byChange != 0 ? byChange : a.document.id.compareTo(b.document.id);
    });
  }

  static DocumentSummary _summary(
    Document document,
    List<DocumentPage> pages,
  ) => (
    document: document,
    pageCount: pages.length,
    changedAt: pages.fold(
      document.createdAt,
      (latest, page) =>
          page.changedAt.isAfter(latest) ? page.changedAt : latest,
    ),
    firstPage: pages.firstOrNull,
  );

  /// Null for a document in the trash, unless [includeTrashed].
  @override
  Future<Document?> find(EntityId id, {bool includeTrashed = false}) async =>
      read(
        'SELECT d.* FROM documents d WHERE d.id = ? '
        '${includeTrashed ? '' : 'AND ${_isActive('d.id')}'}',
        ['$id'],
      ).map(_document).firstOrNull;

  @override
  Future<void> save(Document document) async => change(() {
    final id = '${document.id}';
    register(id, 'document');
    final isChanged = write(
      'INSERT INTO documents (id, title, created_at, notebook_id) '
      'VALUES (?, ?, ?, ?) ON CONFLICT DO UPDATE SET '
      'title = excluded.title, notebook_id = excluded.notebook_id '
      'WHERE (title, notebook_id) IS NOT '
      '(excluded.title, excluded.notebook_id)',
      [
        id,
        document.title,
        toMicros(document.createdAt),
        document.notebookId?.toString(),
      ],
    );
    if (isChanged) noteChange(id);
  });

  @override
  Future<List<DocumentPage>> pagesOf(EntityId documentId) async => [
    for (final row in read(
      'SELECT p.* FROM document_pages p WHERE p.document_id = ? '
      'AND ${_isActive('p.id')} AND ${_isActive('p.document_id')} '
      'ORDER BY p.place, p.id',
      ['$documentId'],
    ))
      _page(row),
  ];

  /// Null for a page in the trash, or in a document in the trash, unless
  /// [includeTrashed].
  @override
  Future<DocumentPage?> findPage(
    EntityId id, {
    bool includeTrashed = false,
  }) async => read(
    'SELECT p.* FROM document_pages p WHERE p.id = ? '
    '${includeTrashed ? '' : 'AND ${_isActive('p.id')} AND ${_isActive('p.document_id')}'}',
    ['$id'],
  ).map(_page).firstOrNull;

  @override
  Future<String> textOf(EntityId pageId) async {
    final payload =
        read(
              'SELECT b.payload FROM surfaces s '
              'JOIN blocks b ON b.surface_id = s.id '
              "WHERE s.owner_id = ? AND b.type = 'text'",
              ['$pageId'],
            ).firstOrNull?['payload']
            as String?;
    if (payload == null) return '';
    final content = jsonDecode(payload) as Map<String, Object?>;
    return content['text'] as String? ?? '';
  }

  @override
  Future<void> savePage(DocumentPage page, {String? text}) async => change(() {
    _savePage(page);
    if (text != null) saveText('${page.id}', text);
  });

  @override
  Future<void> savePages(List<DocumentPage> pages) async =>
      change(() => pages.forEach(_savePage));

  void _savePage(DocumentPage page) {
    final id = '${page.id}';
    register(id, 'document_page');
    final isChanged = write(
      'INSERT INTO document_pages '
      '(id, document_id, place, title, created_at, changed_at) '
      'VALUES (?, ?, ?, ?, ?, ?) ON CONFLICT DO UPDATE SET '
      'document_id = excluded.document_id, place = excluded.place, '
      'title = excluded.title, changed_at = excluded.changed_at '
      'WHERE (document_id, place, title, changed_at) IS NOT '
      '(excluded.document_id, excluded.place, excluded.title, '
      'excluded.changed_at)',
      [
        id,
        '${page.documentId}',
        page.place,
        page.title,
        toMicros(page.createdAt),
        toMicros(page.changedAt),
      ],
    );
    if (isChanged) noteChange(id);
  }

  static Document _document(Row row) => Document(
    id: toId(row['id'])!,
    title: row['title'] as String,
    createdAt: fromMicros(row['created_at']),
    notebookId: toId(row['notebook_id']),
  );

  static DocumentPage _page(Row row) => DocumentPage(
    id: toId(row['id'])!,
    documentId: toId(row['document_id'])!,
    place: row['place'] as double,
    title: row['title'] as String,
    createdAt: fromMicros(row['created_at']),
    changedAt: fromMicros(row['changed_at']),
  );
}
