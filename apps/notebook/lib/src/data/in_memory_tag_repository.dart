import 'package:notebook_core/notebook_core.dart';

/// Keeps tags in memory, so they are lost when the app closes. P2 replaces
/// this with a database.
final class InMemoryTagRepository implements TagRepository {
  final Map<EntityId, Tag> _tags = {};

  @override
  Future<List<Tag>> list() async =>
      _tags.values.toList()..sort(Tag.compareByName);

  @override
  Future<void> save(Tag tag) async {
    _tags[tag.id] = tag;
  }
}
