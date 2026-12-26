import '../identity/entity_id.dart';
import 'journal_entry.dart';

/// Where journal entries are kept. See `NotebookRepository` for why this is
/// an interface.
abstract interface class JournalRepository {
  /// Up to [limit] entries, in the order of [JournalEntry.compareNewestFirst]
  /// (PN-PER-009).
  ///
  /// For the next page, pass the last entry of this page as [after]. With a
  /// [notebookId], only entries in that notebook are returned. With
  /// [onlyUnfiled], only entries that are in no notebook are returned. With
  /// [outsideCollections], only entries that are in no collection.
  Future<List<JournalEntry>> page({
    required int limit,
    JournalEntry? after,
    EntityId? notebookId,
    bool onlyUnfiled = false,
    bool outsideCollections = false,
  });

  /// The entry with this [id], or null if there isn't one.
  Future<JournalEntry?> find(EntityId id);

  /// The highest [JournalEntry.postItNumber] so far, or 0 if there is none.
  Future<int> lastPostItNumber();

  /// Adds [entry], or replaces the stored one with the same id.
  Future<void> save(JournalEntry entry);
}
