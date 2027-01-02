import '../collection/collection.dart';
import '../document/document.dart';
import '../document/document_page.dart';
import '../identity/entity_id.dart';
import '../journal/journal_entry.dart';
import '../notebook/notebook.dart';
import '../template/own_template.dart';

/// Something in the trash: a notebook, an entry, a document, a document's page,
/// a collection or a template (PN-UI-014). It can be restored until the user
/// deletes it for good (PN-HIS-012).
final class TrashedItem {
  const TrashedItem.notebook(
    Notebook this.notebook, {
    required this.trashedAt,
    this.entryCount = 0,
    this.documentCount = 0,
  }) : entry = null,
       document = null,
       page = null,
       collection = null,
       template = null,
       pageCount = 0;

  const TrashedItem.entry(JournalEntry this.entry, {required this.trashedAt})
    : notebook = null,
      document = null,
      page = null,
      collection = null,
      template = null,
      entryCount = 0,
      documentCount = 0,
      pageCount = 0;

  /// A document, with the [pageCount] pages in it (PN-DOC-013).
  const TrashedItem.document(
    Document this.document, {
    required this.trashedAt,
    this.pageCount = 0,
  }) : notebook = null,
       entry = null,
       page = null,
       collection = null,
       template = null,
       entryCount = 0,
       documentCount = 0;

  /// One page, taken out of [document], which isn't in the trash itself.
  const TrashedItem.page(
    DocumentPage this.page, {
    required Document this.document,
    required this.trashedAt,
  }) : notebook = null,
       entry = null,
       collection = null,
       template = null,
       entryCount = 0,
       documentCount = 0,
       pageCount = 0;

  const TrashedItem.collection(
    Collection this.collection, {
    required this.trashedAt,
  }) : notebook = null,
       entry = null,
       document = null,
       page = null,
       template = null,
       entryCount = 0,
       documentCount = 0,
       pageCount = 0;

  const TrashedItem.template(
    OwnTemplate this.template, {
    required this.trashedAt,
  }) : notebook = null,
       entry = null,
       document = null,
       page = null,
       collection = null,
       entryCount = 0,
       documentCount = 0,
       pageCount = 0;

  /// Set for a notebook, otherwise null.
  final Notebook? notebook;

  /// Set for an entry, otherwise null.
  final JournalEntry? entry;

  /// Set for a document, and for a page: the document it goes back into.
  final Document? document;

  /// Set for a page of a document, otherwise null.
  final DocumentPage? page;

  /// Set for a collection, otherwise null. What it holds stays where it is.
  final Collection? collection;

  /// Set for a template, otherwise null.
  final OwnTemplate? template;

  final DateTime trashedAt;

  /// For a notebook: how many of its entries went to the trash with it.
  final int entryCount;

  /// For a notebook: how many of its documents went to the trash with it.
  final int documentCount;

  /// For a document: how many pages it has.
  final int pageCount;

  EntityId get id =>
      notebook?.id ??
      entry?.id ??
      page?.id ??
      document?.id ??
      collection?.id ??
      template!.id;
}

/// How long something stays in the trash before the app suggests emptying it,
/// and how long "Not now" waits (PN-TBD-011).
const trashReminderAfter = Duration(days: 21);

/// Whether to suggest emptying the trash: something has been in it for
/// [trashReminderAfter], and the user didn't say "Not now" since.
bool isTrashReminderDue({
  required DateTime? oldest,
  required DateTime? notBefore,
  required DateTime now,
}) =>
    oldest != null &&
    now.difference(oldest) >= trashReminderAfter &&
    (notBefore == null || !now.isBefore(notBefore));

/// The trash: Active, Trashed and Purged (PN-HIS-010).
///
/// Things in the trash keep their id and everything that points to them
/// (PN-HIS-011). Lists and pages of notebooks and entries leave them out.
abstract interface class TrashRepository {
  /// What is in the trash, the latest first. What went with a notebook is
  /// counted in [TrashedItem.entryCount] and [TrashedItem.documentCount], not
  /// listed. A page whose document is in the trash too isn't listed either.
  Future<List<TrashedItem>> list();

  /// Moves an entry to the trash. [now] is for tests.
  Future<void> trashEntry(EntityId id, {DateTime? now});

  /// Moves a document to the trash. Its pages go and come back with it
  /// (PN-DOC-013, PN-DOC-014).
  Future<void> trashDocument(EntityId id, {DateTime? now});

  /// Moves one page of a document to the trash (PN-DOC-005).
  Future<void> trashPage(EntityId id, {DateTime? now});

  /// Moves a notebook to the trash, with those of its entries and documents
  /// that are in [entries] and [documents]. The others stay, and show as being
  /// in no notebook until it is restored (PN-DAT-009).
  Future<void> trashNotebook(
    EntityId id, {
    Set<EntityId> entries = const {},
    Set<EntityId> documents = const {},
    DateTime? now,
  });

  /// Moves a collection to the trash. What it holds isn't touched
  /// (PN-DAT-010).
  Future<void> trashCollection(EntityId id, {DateTime? now});

  /// Moves one of the owner's templates to the trash. Entries that started
  /// from it aren't touched.
  Future<void> trashTemplate(EntityId id, {DateTime? now});

  /// Brings something back from the trash. A notebook brings back the entries
  /// and documents that went with it.
  Future<void> restore(EntityId id);

  /// Deletes something in the trash for good (PN-HIS-012). A notebook takes
  /// what went with it; its other entries and documents end up in no notebook.
  /// A document takes all its pages.
  /// Only a marker with the id is kept, so that a backup can't bring it back
  /// (PN-DAT-036).
  Future<void> deleteForever(EntityId id);

  /// Deletes everything in the trash for good.
  Future<void> empty();

  /// Whether to suggest emptying the trash. See [isTrashReminderDue].
  Future<bool> isReminderDue([DateTime? now]);

  /// Waits [trashReminderAfter] before suggesting it again.
  Future<void> remindLater([DateTime? now]);
}
