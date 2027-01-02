import '../identity/entity_id.dart';
import 'document.dart';
import 'document_page.dart';

/// What a document's card shows, without reading its pages.
typedef DocumentSummary = ({
  Document document,
  int pageCount,

  /// When the document or one of its pages last changed.
  DateTime changedAt,

  /// The page to show a small picture of, or null if it has no pages.
  DocumentPage? firstPage,
});

/// Where documents and their pages are kept. See `NotebookRepository` for why
/// this is an interface. How a page is laid out is in `PageRepository`, under
/// the page's id.
///
/// Documents and pages in the trash are left out of all of these.
abstract interface class DocumentRepository {
  /// The documents, the one changed last first. With a [notebookId], only those
  /// in that notebook. With [onlyUnfiled], only those in no notebook, or in one
  /// that is in the trash (PN-DAT-009).
  Future<List<DocumentSummary>> list({
    EntityId? notebookId,
    bool onlyUnfiled = false,
  });

  /// The document with [id], or null if there is none.
  Future<Document?> find(EntityId id);

  /// Adds [document], or replaces the one with the same id.
  Future<void> save(Document document);

  /// The pages of a document in order, without what is on them (PN-PER-005).
  Future<List<DocumentPage>> pagesOf(EntityId documentId);

  /// The page with [id], or null if there is none (PN-DOC-015).
  Future<DocumentPage?> findPage(EntityId id);

  /// The writing on the page with [id], apart from its text boxes.
  Future<String> textOf(EntityId pageId);

  /// Adds [page], or replaces the one with the same id. Its document must be
  /// saved already. With [text], its writing too.
  Future<void> savePage(DocumentPage page, {String? text});

  /// Saves several pages at once, for a new order. Either all are saved or
  /// none.
  Future<void> savePages(List<DocumentPage> pages);
}
