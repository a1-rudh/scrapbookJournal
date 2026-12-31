import '../identity/entity_id.dart';
import 'own_template.dart';

/// Where the owner's templates are kept. See `NotebookRepository` for why this
/// is an interface. The ones that come with the app aren't in it.
abstract interface class TemplateRepository {
  /// The templates that aren't in the trash, by name.
  Future<List<OwnTemplate>> list();

  /// The template with [id], or null if there is none or it is in the trash.
  Future<OwnTemplate?> find(EntityId id);

  /// Adds [template], or replaces the one with the same id.
  Future<void> save(OwnTemplate template);
}
