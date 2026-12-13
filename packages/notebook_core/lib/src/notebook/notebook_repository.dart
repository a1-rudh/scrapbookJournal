import '../identity/entity_id.dart';
import 'notebook.dart';

/// Where notebooks are kept.
///
/// This only says what a store must be able to do. The app uses a database,
/// and tests keep everything in memory.
abstract interface class NotebookRepository {
  /// The active notebooks, or the archived ones if [archived] is true, in the
  /// order of [Notebook.compareForDashboard].
  Future<List<Notebook>> list({bool archived = false});

  /// The notebook with this [id], or null if there isn't one.
  Future<Notebook?> find(EntityId id);

  /// Adds [notebook], or replaces the stored one with the same id.
  Future<void> save(Notebook notebook);
}
