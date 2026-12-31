import 'package:notebook_core/notebook_core.dart';

/// Keeps the owner's templates in memory, so they are lost when the app
/// closes. For tests, and for devices that the app can't save on yet.
final class InMemoryTemplateRepository implements TemplateRepository {
  final Map<EntityId, OwnTemplate> _templates = {};

  /// Set by the trash, which hides what it holds.
  bool Function(EntityId id) isTrashed = (_) => false;

  @override
  Future<List<OwnTemplate>> list() async =>
      _templates.values.where((template) => !isTrashed(template.id)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  @override
  Future<OwnTemplate?> find(EntityId id) async =>
      isTrashed(id) ? null : _templates[id];

  /// Like [find], but also finds a template in the trash. For the trash.
  OwnTemplate? findAny(EntityId id) => _templates[id];

  @override
  Future<void> save(OwnTemplate template) async =>
      _templates[template.id] = template;

  /// For the trash: deletes a template for good.
  void remove(EntityId id) => _templates.remove(id);
}
