import 'dart:math';

import 'package:notebook_core/notebook_core.dart';

/// Keeps journal entries in memory, so they are lost when the app closes. For tests,
/// and for devices that the app can't save on yet.
base class InMemoryJournalRepository implements JournalRepository {
  final Map<EntityId, JournalEntry> _entries = {};

  @override
  Future<List<JournalEntry>> page({
    required int limit,
    JournalEntry? after,
    EntityId? notebookId,
    bool onlyUnfiled = false,
  }) async {
    final matches = _entries.values.where((entry) {
      if (notebookId != null && entry.notebookId != notebookId) return false;
      if (onlyUnfiled && entry.notebookId != null) return false;
      return after == null || JournalEntry.compareNewestFirst(after, entry) < 0;
    }).toList()..sort(JournalEntry.compareNewestFirst);
    return matches.take(limit).toList();
  }

  @override
  Future<JournalEntry?> find(EntityId id) async => _entries[id];

  @override
  Future<int> lastPostItNumber() async => _entries.values.fold<int>(
    0,
    (highest, entry) => max(highest, entry.postItNumber ?? 0),
  );

  @override
  Future<void> save(JournalEntry entry) async {
    _entries[entry.id] = entry;
  }
}
