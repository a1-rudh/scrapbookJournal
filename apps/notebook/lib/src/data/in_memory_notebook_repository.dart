import 'package:notebook_core/notebook_core.dart';

/// Keeps notebooks in memory, so they are lost when the app closes. For tests,
/// and for devices that the app can't save on yet.
final class InMemoryNotebookRepository implements NotebookRepository {
  final Map<EntityId, Notebook> _notebooks = {};

  /// Set by the trash, which hides what it holds.
  bool Function(EntityId id) isTrashed = (_) => false;

  @override
  Future<List<Notebook>> list({bool archived = false}) async =>
      _notebooks.values
          .where(
            (notebook) =>
                notebook.isArchived == archived && !isTrashed(notebook.id),
          )
          .toList()
        ..sort(Notebook.compareForDashboard);

  /// Null for a notebook in the trash, unless [includeTrashed].
  @override
  Future<Notebook?> find(EntityId id, {bool includeTrashed = false}) async =>
      includeTrashed || !isTrashed(id) ? _notebooks[id] : null;

  @override
  Future<void> save(Notebook notebook) async {
    _notebooks[notebook.id] = notebook;
  }

  /// For the trash. True if there was such a notebook.
  bool remove(EntityId id) => _notebooks.remove(id) != null;
}
