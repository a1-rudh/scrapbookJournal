import 'package:notebook_core/notebook_core.dart';

/// Keeps notebooks in memory, so they are lost when the app closes. For tests,
/// and for devices that the app can't save on yet.
final class InMemoryNotebookRepository implements NotebookRepository {
  final Map<EntityId, Notebook> _notebooks = {};

  @override
  Future<List<Notebook>> list({bool archived = false}) async =>
      _notebooks.values
          .where((notebook) => notebook.isArchived == archived)
          .toList()
        ..sort(Notebook.compareForDashboard);

  @override
  Future<Notebook?> find(EntityId id) async => _notebooks[id];

  @override
  Future<void> save(Notebook notebook) async {
    _notebooks[notebook.id] = notebook;
  }
}
