import 'tag.dart';

/// Where tags are kept. See `NotebookRepository` for why this is an
/// interface.
abstract interface class TagRepository {
  /// Every tag, in the order of [Tag.compareByName].
  Future<List<Tag>> list();

  /// Adds [tag], or replaces the stored one with the same id.
  Future<void> save(Tag tag);
}
