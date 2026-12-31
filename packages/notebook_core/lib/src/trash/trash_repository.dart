import '../collection/collection.dart';
import '../identity/entity_id.dart';
import '../journal/journal_entry.dart';
import '../notebook/notebook.dart';
import '../template/own_template.dart';

/// A notebook, an entry, a collection or a template in the trash (PN-UI-014). It can be
/// restored until the user deletes it for good (PN-HIS-012).
final class TrashedItem {
  const TrashedItem.notebook(
    Notebook this.notebook, {
    required this.trashedAt,
    this.entryCount = 0,
  }) : entry = null,
       collection = null,
       template = null;

  const TrashedItem.entry(JournalEntry this.entry, {required this.trashedAt})
    : notebook = null,
      collection = null,
      template = null,
      entryCount = 0;

  const TrashedItem.collection(
    Collection this.collection, {
    required this.trashedAt,
  }) : notebook = null,
       entry = null,
       template = null,
       entryCount = 0;

  const TrashedItem.template(
    OwnTemplate this.template, {
    required this.trashedAt,
  }) : notebook = null,
       entry = null,
       collection = null,
       entryCount = 0;

  /// Set for a notebook, otherwise null.
  final Notebook? notebook;

  /// Set for an entry, otherwise null.
  final JournalEntry? entry;

  /// Set for a collection, otherwise null. What it holds stays where it is.
  final Collection? collection;

  /// Set for a template, otherwise null.
  final OwnTemplate? template;

  final DateTime trashedAt;

  /// For a notebook: how many of its entries went to the trash with it.
  final int entryCount;

  EntityId get id =>
      notebook?.id ?? entry?.id ?? collection?.id ?? template!.id;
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
  /// What is in the trash, the latest first. Entries that went with a
  /// notebook are counted in [TrashedItem.entryCount], not listed.
  Future<List<TrashedItem>> list();

  /// Moves an entry to the trash. [now] is for tests.
  Future<void> trashEntry(EntityId id, {DateTime? now});

  /// Moves a notebook to the trash, with those of its entries that are in
  /// [entries]. Its other entries stay, and show as being in no notebook
  /// until it is restored (PN-DAT-009).
  Future<void> trashNotebook(
    EntityId id, {
    Set<EntityId> entries = const {},
    DateTime? now,
  });

  /// Moves a collection to the trash. What it holds isn't touched
  /// (PN-DAT-010).
  Future<void> trashCollection(EntityId id, {DateTime? now});

  /// Moves one of the owner's templates to the trash. Entries that started
  /// from it aren't touched.
  Future<void> trashTemplate(EntityId id, {DateTime? now});

  /// Brings something back from the trash. A notebook brings back the entries
  /// that went with it.
  Future<void> restore(EntityId id);

  /// Deletes something in the trash for good (PN-HIS-012). A notebook takes
  /// the entries that went with it; its other entries end up in no notebook.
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
