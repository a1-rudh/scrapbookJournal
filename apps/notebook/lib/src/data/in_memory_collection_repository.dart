import 'package:notebook_core/notebook_core.dart';

import 'in_memory_journal_repository.dart';
import 'in_memory_notebook_repository.dart';

/// Keeps collections in memory, so they are lost when the app closes. For
/// tests, and for devices that the app can't save on yet.
///
/// Unlike the database, [recent] only notices changes to the collection
/// itself, not to the writing of what it holds.
final class InMemoryCollectionRepository implements CollectionRepository {
  InMemoryCollectionRepository(this.notebooks, this.journal) {
    journal.isFiled = (id) => _filed.contains(id);
  }

  final InMemoryNotebookRepository notebooks;
  final InMemoryJournalRepository journal;

  final Map<EntityId, Collection> _collections = {};
  final Map<EntityId, Set<EntityId>> _items = {};
  final Map<EntityId, DateTime> _changedAt = {};
  final Map<EntityId, DateTime> _openedAt = {};

  /// Set by the trash, which hides what it holds.
  bool Function(EntityId id) isTrashed = (_) => false;

  Iterable<Collection> get _active =>
      _collections.values.where((collection) => !isTrashed(collection.id));

  Set<EntityId> get _filed => {
    for (final collection in _active) ...?_items[collection.id],
  };

  @override
  Future<List<Collection>> list() async =>
      _active.toList()..sort((a, b) => a.name.compareTo(b.name));

  @override
  Future<List<Collection>> recent() async {
    DateTime when(Collection c) {
      final changed = _changedAt[c.id] ?? c.createdAt;
      final opened = _openedAt[c.id];
      return opened != null && opened.isAfter(changed) ? opened : changed;
    }

    return _active.toList()..sort((a, b) => when(b).compareTo(when(a)));
  }

  @override
  Future<Collection?> find(EntityId id) async =>
      isTrashed(id) ? null : _collections[id];

  /// Like [find], but also finds a collection in the trash. For the trash.
  Collection? findAny(EntityId id) => _collections[id];

  @override
  Future<void> save(Collection collection) async {
    final before = _collections[collection.id];
    if (before != null && before.name == collection.name) return;
    _collections[collection.id] = collection;
    _changed(collection.id);
  }

  @override
  Future<Set<EntityId>> collectionsOf(EntityId item) async => {
    for (final collection in _active)
      if (_items[collection.id]?.contains(item) ?? false) collection.id,
  };

  @override
  Future<void> setCollectionsOf(
    EntityId item,
    Set<EntityId> collections,
  ) async {
    // Collections in the trash keep what they held, for when they come back.
    for (final id in [for (final collection in _active) collection.id]) {
      final items = _items.putIfAbsent(id, () => {});
      final isChanged = collections.contains(id)
          ? items.add(item)
          : items.remove(item);
      if (isChanged) _changed(id);
    }
  }

  @override
  Future<Set<EntityId>> filed() async => _filed;

  @override
  Future<List<Notebook>> notebooksIn(EntityId collection) async {
    final inside = <Notebook>[];
    for (final id in _items[collection] ?? const <EntityId>{}) {
      final notebook = await notebooks.find(id);
      if (notebook != null && !notebook.isArchived) inside.add(notebook);
    }
    return inside..sort(Notebook.compareForDashboard);
  }

  @override
  Future<List<JournalEntry>> entriesIn(EntityId collection) async {
    final inside = <JournalEntry>[];
    for (final id in _items[collection] ?? const <EntityId>{}) {
      if (await journal.find(id) case final entry?) inside.add(entry);
    }
    return inside..sort(JournalEntry.compareNewestFirst);
  }

  @override
  Future<void> markOpened(EntityId collection, [DateTime? now]) async {
    _openedAt[collection] = (now ?? DateTime.now()).toUtc();
  }

  /// For the trash: deletes a collection for good.
  void remove(EntityId id) {
    _collections.remove(id);
    _items.remove(id);
  }

  /// For the trash: something deleted for good leaves its collections.
  void forget(EntityId item) {
    for (final MapEntry(key: id, value: items) in _items.entries) {
      if (items.remove(item)) _changed(id);
    }
  }

  void _changed(EntityId id) => _changedAt[id] = DateTime.now().toUtc();
}
