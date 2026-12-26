import '../identity/entity_id.dart';
import '../journal/journal_entry.dart';
import '../notebook/notebook.dart';
import 'collection.dart';

/// Where collections, and what each holds, are kept. See `NotebookRepository`
/// for why this is an interface.
///
/// Collections in the trash are left out everywhere, and so is what they hold:
/// a notebook in a trashed collection counts as being in no collection.
abstract interface class CollectionRepository {
  /// Every collection, by name.
  Future<List<Collection>> list();

  /// Collections by when they were last opened or changed, whichever is
  /// later, the most recent first (owner's choice, 2026-12-25). A change to a
  /// notebook or entry in a collection counts as a change to it.
  Future<List<Collection>> recent();

  /// The collection with this [id], or null if there isn't one.
  Future<Collection?> find(EntityId id);

  /// Adds [collection], or replaces the stored one with the same id.
  Future<void> save(Collection collection);

  /// The collections that hold the notebook or entry [item].
  Future<Set<EntityId>> collectionsOf(EntityId item);

  /// Puts the notebook or entry [item] in exactly [collections]. Each
  /// collection it joins or leaves counts as changed.
  Future<void> setCollectionsOf(EntityId item, Set<EntityId> collections);

  /// Everything that is in at least one collection.
  Future<Set<EntityId>> filed();

  /// The notebooks in [collection] that aren't archived, in dashboard order.
  Future<List<Notebook>> notebooksIn(EntityId collection);

  /// The entries in [collection], newest first.
  Future<List<JournalEntry>> entriesIn(EntityId collection);

  /// Notes that the owner opened [collection], for [recent]. This is kept on
  /// the device only: opening isn't a change to the notes.
  Future<void> markOpened(EntityId collection, [DateTime? now]);
}
