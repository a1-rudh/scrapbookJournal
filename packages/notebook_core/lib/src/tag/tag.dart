import '../identity/entity_id.dart';

/// A label for a topic, such as "programming" or "life".
///
/// Entries refer to a tag by its [id], so one tag can be on many entries.
/// Tags are flat for now; tags inside other tags (PN-DAT-012) come later.
final class Tag {
  /// Rebuilds a tag that already exists, for example from storage.
  /// For a new one, use [Tag.create].
  const Tag({required this.id, required this.name});

  /// Makes a new tag with a new [id].
  ///
  /// Throws an [ArgumentError] if [name] is blank after [cleanName].
  factory Tag.create(String name) {
    final clean = cleanName(name);
    if (clean.isEmpty) throw ArgumentError('A tag needs a name.');
    return Tag(id: EntityId.generate(), name: clean);
  }

  final EntityId id;
  final String name;

  /// Whether someone typing [other] means this tag. Capitals don't matter.
  bool isNamed(String other) =>
      name.toLowerCase() == cleanName(other).toLowerCase();

  /// Removes a leading # and extra spaces.
  static String cleanName(String name) => name
      .trim()
      .replaceFirst(RegExp('^#+'), '')
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');

  /// Alphabetical order, ignoring capitals.
  static int compareByName(Tag a, Tag b) {
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.id.compareTo(b.id);
  }
}
