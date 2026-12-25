import '../identity/entity_id.dart';

/// A named group of notebooks and entries, such as "Calculus" or "Trips"
/// (PN-UI-006).
///
/// A collection only points to what it holds. The same notebook or entry can
/// be in several collections, and deleting a collection never deletes what is
/// in it (PN-DAT-008, PN-DAT-010).
final class Collection {
  /// Rebuilds a collection that already exists, for example from storage.
  /// For a new one, use [Collection.create].
  const Collection({
    required this.id,
    required this.name,
    required this.createdAt,
  });

  /// Makes a new collection with a new [id].
  ///
  /// Throws an [ArgumentError] if [name] is blank. [now] is for tests.
  factory Collection.create({required String name, DateTime? now}) =>
      Collection(
        id: EntityId.generate(),
        name: _checkedName(name),
        createdAt: (now ?? DateTime.now()).toUtc(),
      );

  final EntityId id;
  final String name;
  final DateTime createdAt;

  /// Throws an [ArgumentError] if [newName] is blank.
  Collection rename(String newName) =>
      Collection(id: id, name: _checkedName(newName), createdAt: createdAt);

  static String _checkedName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('A collection needs a name.');
    }
    return trimmed;
  }
}
