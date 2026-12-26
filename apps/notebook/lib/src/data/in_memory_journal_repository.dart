import 'dart:math';

import 'package:notebook_core/notebook_core.dart';

/// Keeps journal entries in memory, so they are lost when the app closes. For tests,
/// and for devices that the app can't save on yet.
base class InMemoryJournalRepository implements JournalRepository {
  final Map<EntityId, JournalEntry> _entries = {};

  /// Set by the trash, which hides what it holds.
  bool Function(EntityId id) isTrashed = (_) => false;

  /// Set by the collections: whether an entry is in one.
  bool Function(EntityId id) isFiled = (_) => false;

  /// Entries in the trash are left out. An entry whose notebook is in the
  /// trash counts as being in no notebook (PN-DAT-009).
  @override
  Future<List<JournalEntry>> page({
    required int limit,
    JournalEntry? after,
    EntityId? notebookId,
    bool onlyUnfiled = false,
    bool outsideCollections = false,
  }) async {
    final matches = _entries.values.where((entry) {
      if (isTrashed(entry.id)) return false;
      if (notebookId != null && entry.notebookId != notebookId) return false;
      final inside = entry.notebookId;
      if (onlyUnfiled && inside != null && !isTrashed(inside)) return false;
      if (outsideCollections && isFiled(entry.id)) return false;
      return after == null || JournalEntry.compareNewestFirst(after, entry) < 0;
    }).toList()..sort(JournalEntry.compareNewestFirst);
    return matches.take(limit).toList();
  }

  /// Null for an entry in the trash, unless [includeTrashed].
  @override
  Future<JournalEntry?> find(
    EntityId id, {
    bool includeTrashed = false,
  }) async => includeTrashed || !isTrashed(id) ? _entries[id] : null;

  @override
  Future<int> lastPostItNumber() async => _entries.values.fold<int>(
    0,
    (highest, entry) => max(highest, entry.postItNumber ?? 0),
  );

  @override
  Future<void> save(JournalEntry entry) async {
    _entries[entry.id] = entry;
  }

  /// Every entry, also those in the trash. For the trash.
  Iterable<JournalEntry> get all => [..._entries.values];

  /// For the trash.
  void remove(EntityId id) => _entries.remove(id);
}
