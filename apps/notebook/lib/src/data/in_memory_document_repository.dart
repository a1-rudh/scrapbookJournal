import 'package:notebook_core/notebook_core.dart';

/// Keeps documents in memory, so they are lost when the app closes. For tests,
/// and for devices that the app can't save on yet.
base class InMemoryDocumentRepository implements DocumentRepository {
  final Map<EntityId, Document> _documents = {};
  final Map<EntityId, DocumentPage> _pages = {};
  final Map<EntityId, String> _texts = {};

  /// Set by the trash, which hides what it holds.
  bool Function(EntityId id) isTrashed = (_) => false;

  @override
  Future<List<DocumentSummary>> list({
    EntityId? notebookId,
    bool onlyUnfiled = false,
  }) async {
    final summaries = <DocumentSummary>[];
    for (final document in _documents.values) {
      if (isTrashed(document.id)) continue;
      final inside = document.notebookId;
      if (notebookId != null && inside != notebookId) continue;
      if (onlyUnfiled && inside != null && !isTrashed(inside)) continue;
      final pages = await pagesOf(document.id);
      summaries.add((
        document: document,
        pageCount: pages.length,
        changedAt: pages.fold(
          document.createdAt,
          (latest, page) =>
              page.changedAt.isAfter(latest) ? page.changedAt : latest,
        ),
        firstPage: pages.firstOrNull,
      ));
    }
    return summaries..sort((a, b) => b.changedAt.compareTo(a.changedAt));
  }

  @override
  Future<Document?> find(EntityId id) async =>
      isTrashed(id) ? null : _documents[id];

  @override
  Future<void> save(Document document) async =>
      _documents[document.id] = document;

  @override
  Future<List<DocumentPage>> pagesOf(EntityId documentId) async => [
    if (!isTrashed(documentId))
      for (final page in allPagesOf(documentId))
        if (!isTrashed(page.id)) page,
  ]..sort(DocumentPage.compareInDocument);

  @override
  Future<DocumentPage?> findPage(EntityId id) async {
    final page = _pages[id];
    return page == null || isTrashed(id) || isTrashed(page.documentId)
        ? null
        : page;
  }

  @override
  Future<String> textOf(EntityId pageId) async => _texts[pageId] ?? '';

  @override
  Future<void> savePage(DocumentPage page, {String? text}) async {
    _pages[page.id] = page;
    if (text != null) _texts[page.id] = text;
  }

  @override
  Future<void> savePages(List<DocumentPage> pages) async {
    for (final page in pages) {
      _pages[page.id] = page;
    }
  }

  // The rest is for the trash.

  Iterable<Document> get all => [..._documents.values];

  Document? findAny(EntityId id) => _documents[id];

  DocumentPage? findAnyPage(EntityId id) => _pages[id];

  List<DocumentPage> allPagesOf(EntityId documentId) => [
    for (final page in _pages.values)
      if (page.documentId == documentId) page,
  ];

  /// Deletes a document for good, and returns the ids of its pages, which are
  /// deleted too.
  List<EntityId> remove(EntityId id) {
    _documents.remove(id);
    final pages = [for (final page in allPagesOf(id)) page.id];
    pages.forEach(removePage);
    return pages;
  }

  void removePage(EntityId id) {
    _pages.remove(id);
    _texts.remove(id);
  }
}
