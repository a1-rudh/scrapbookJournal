import '../identity/entity_id.dart';

/// A notebook the user files journal entries in.
///
/// A notebook never changes in place. Methods such as [rename] return a new
/// copy with the same [id] (PN-DAT-001), and the caller saves that copy.
///
/// A notebook holds no entries. Each entry says which notebook it is in, so
/// membership stays separate from ownership (PN-DAT-005).
final class Notebook {
  /// Rebuilds a notebook that already exists, for example from storage.
  /// For a new one, use [Notebook.create].
  const Notebook({
    required this.id,
    required this.name,
    required this.createdAt,
    this.isPinned = false,
    this.isArchived = false,
  });

  /// Makes a new notebook with a new [id].
  ///
  /// Throws an [ArgumentError] if [name] is blank. [now] is for tests.
  factory Notebook.create({required String name, DateTime? now}) => Notebook(
    id: EntityId.generate(),
    name: _checkedName(name),
    createdAt: (now ?? DateTime.now()).toUtc(),
  );

  final EntityId id;
  final String name;
  final DateTime createdAt;
  final bool isPinned;
  final bool isArchived;

  /// Throws an [ArgumentError] if [newName] is blank.
  Notebook rename(String newName) => _copy(name: _checkedName(newName));

  Notebook pin() => _copy(isPinned: true);

  Notebook unpin() => _copy(isPinned: false);

  /// Hides the notebook from the dashboard. Its entries are not affected.
  Notebook archive() => _copy(isArchived: true);

  /// Brings an archived notebook back, pinned if it was pinned before.
  Notebook restore() => _copy(isArchived: false);

  /// Dashboard order: pinned notebooks first, then the newest first.
  static int compareForDashboard(Notebook a, Notebook b) {
    if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
    final byCreation = b.createdAt.compareTo(a.createdAt);
    return byCreation != 0 ? byCreation : a.id.compareTo(b.id);
  }

  Notebook _copy({String? name, bool? isPinned, bool? isArchived}) => Notebook(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
    isPinned: isPinned ?? this.isPinned,
    isArchived: isArchived ?? this.isArchived,
  );

  static String _checkedName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('A notebook needs a name.');
    }
    return trimmed;
  }
}
