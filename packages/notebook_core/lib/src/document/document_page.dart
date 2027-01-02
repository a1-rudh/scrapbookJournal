import '../identity/entity_id.dart';
import '../order/place.dart';

/// One page of a document (PN-DOC-003), without what is on it, so that a long
/// document can be listed without reading it all (PN-PER-005).
///
/// Its writing, boxes and pictures are kept like those of an entry, under
/// [id]. So they stay with it when it moves to another document (PN-DOC-008).
final class DocumentPage {
  /// Rebuilds a page that already exists, for example from storage. For a new
  /// one, use [DocumentPage.create].
  const DocumentPage({
    required this.id,
    required this.documentId,
    required this.place,
    required this.createdAt,
    required this.changedAt,
    this.title = '',
  });

  /// Makes a new page with a new [id], after the [others] in the document.
  /// [now] is for tests.
  factory DocumentPage.create({
    required EntityId documentId,
    List<DocumentPage> others = const [],
    DateTime? now,
  }) {
    final moment = (now ?? DateTime.now()).toUtc();
    return DocumentPage(
      id: EntityId.generate(),
      documentId: documentId,
      place: _after(others),
      createdAt: moment,
      changedAt: moment,
    );
  }

  final EntityId id;

  /// The one document it is in (PN-DOC-004).
  final EntityId documentId;

  /// Where it is in the document: smaller comes first. Never use it to point
  /// to a page; use [id] (PN-DOC-015).
  final double place;

  /// Its own title, or empty for none (PN-DOC-006).
  final String title;

  final DateTime createdAt;

  /// When its title or what is on it last changed.
  final DateTime changedAt;

  DocumentPage edit({required String title, DateTime? now}) =>
      _copy(title: title.trim(), changedAt: (now ?? DateTime.now()).toUtc());

  /// Moves it to the end of another document, after the [others] there. Its
  /// identity stays the same (PN-DOC-008).
  DocumentPage moveTo(EntityId document, List<DocumentPage> others) =>
      _copy(documentId: document, place: _after(others));

  /// Puts [page] in [pages] at [index], and returns the pages to save: [page],
  /// and the others if their places had to change. [pages] must be in order.
  static List<DocumentPage> insert(
    List<DocumentPage> pages,
    DocumentPage page,
    int index,
  ) {
    final last = page._copy(place: _after(pages));
    final moved = reorder([...pages, last], pages.length, index);
    return moved.isEmpty ? [last] : moved;
  }

  /// Moves the page at [from] in [pages] to [to], counted as if it had already
  /// been taken out. Returns the pages to save. [pages] must be in order.
  static List<DocumentPage> reorder(
    List<DocumentPage> pages,
    int from,
    int to,
  ) => movePlace(
    pages,
    from,
    to,
    placeOf: (page) => page.place,
    placeAt: (page, place) => page._copy(place: place),
  );

  /// The order of the pages in a document.
  static int compareInDocument(DocumentPage a, DocumentPage b) {
    final byPlace = a.place.compareTo(b.place);
    return byPlace != 0 ? byPlace : a.id.compareTo(b.id);
  }

  static double _after(List<DocumentPage> others) => others.isEmpty
      ? 0
      : others.map((page) => page.place).reduce((a, b) => a > b ? a : b) +
            placeGap;

  DocumentPage _copy({
    EntityId? documentId,
    double? place,
    String? title,
    DateTime? changedAt,
  }) => DocumentPage(
    id: id,
    documentId: documentId ?? this.documentId,
    place: place ?? this.place,
    title: title ?? this.title,
    createdAt: createdAt,
    changedAt: changedAt ?? this.changedAt,
  );
}
