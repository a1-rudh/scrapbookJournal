import '../identity/entity_id.dart';

/// A document: pages in an order, under one title (PN-DOC-001, PN-DOC-002).
///
/// Unlike a journal entry it has no date of its own. It can be in a notebook
/// or in none (PN-DOC-012, owner's choice of 2027-01-01).
///
/// A document never changes in place: each method returns a new copy with the
/// same [id] (PN-DAT-001). It doesn't hold its pages; each page says which
/// document it is in.
final class Document {
  /// Rebuilds a document that already exists, for example from storage. For a
  /// new one, use [Document.create].
  const Document({
    required this.id,
    required this.title,
    required this.createdAt,
    this.notebookId,
  });

  /// Makes a new document with a new [id].
  ///
  /// Throws an [ArgumentError] if [title] is blank. [now] is for tests.
  factory Document.create({
    required String title,
    EntityId? notebookId,
    DateTime? now,
  }) => Document(
    id: EntityId.generate(),
    title: _checkedTitle(title),
    createdAt: (now ?? DateTime.now()).toUtc(),
    notebookId: notebookId,
  );

  final EntityId id;
  final String title;
  final DateTime createdAt;

  /// The notebook it is in, or null for none.
  final EntityId? notebookId;

  /// Throws an [ArgumentError] if [newTitle] is blank.
  Document rename(String newTitle) => Document(
    id: id,
    title: _checkedTitle(newTitle),
    createdAt: createdAt,
    notebookId: notebookId,
  );

  /// Puts it in the notebook with [newNotebookId], or in none. Its identity
  /// and its pages stay the same (PN-DAT-002).
  Document moveTo(EntityId? newNotebookId) => Document(
    id: id,
    title: title,
    createdAt: createdAt,
    notebookId: newNotebookId,
  );

  static String _checkedTitle(String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError('A document needs a title.');
    return trimmed;
  }
}
