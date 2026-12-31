import '../identity/entity_id.dart';
import '../page/cover.dart';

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
    this.position,
    this.cover,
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

  /// Where the owner put the card (PN-UI-004). Null until they move it.
  final double? position;

  /// The picture on the card, or null for a plain coloured cover (PN-UI-018).
  final Cover? cover;

  /// Where the card goes: smaller comes first. Until the owner moves it, the
  /// newest notebook comes first.
  double get place => position ?? -createdAt.microsecondsSinceEpoch.toDouble();

  /// Throws an [ArgumentError] if [newName] is blank.
  Notebook rename(String newName) => _copy(name: _checkedName(newName));

  Notebook placeAt(double position) => _copy(position: position);

  /// Sets the cover picture, or removes it if [newCover] is null.
  Notebook withCover(Cover? newCover) => Notebook(
    id: id,
    name: name,
    createdAt: createdAt,
    isPinned: isPinned,
    isArchived: isArchived,
    position: position,
    cover: newCover,
  );

  /// Moves the card at [from] in [shelf] to [to], counted as if it had
  /// already been taken out. Returns the notebooks to save: usually only the
  /// moved one, but all of them when their places get too close together.
  ///
  /// [shelf] must be in order, and should be all pinned or all not pinned.
  static List<Notebook> reorder(List<Notebook> shelf, int from, int to) {
    final cards = [...shelf];
    final moved = cards.removeAt(from);
    final at = to.clamp(0, cards.length);
    cards.insert(at, moved);
    if (at == from) return const [];
    final before = at > 0 ? cards[at - 1].place : null;
    final after = at < cards.length - 1 ? cards[at + 1].place : null;
    final place = switch ((before, after)) {
      (null, final next?) => next - _gap,
      (final previous?, null) => previous + _gap,
      (final previous?, final next?) => (previous + next) / 2,
      _ => moved.place,
    };
    final fits =
        (before == null || place > before) && (after == null || place < after);
    if (fits) return [moved.placeAt(place)];
    return [
      for (final (index, card) in cards.indexed) card.placeAt(index * _gap),
    ];
  }

  static const _gap = 1024.0;

  Notebook pin() => _copy(isPinned: true);

  Notebook unpin() => _copy(isPinned: false);

  /// Hides the notebook from the dashboard. Its entries are not affected.
  Notebook archive() => _copy(isArchived: true);

  /// Brings an archived notebook back, pinned if it was pinned before.
  Notebook restore() => _copy(isArchived: false);

  /// Dashboard order: pinned notebooks first, then the owner's order
  /// ([place]).
  static int compareForDashboard(Notebook a, Notebook b) {
    if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
    final byPlace = a.place.compareTo(b.place);
    return byPlace != 0 ? byPlace : a.id.compareTo(b.id);
  }

  Notebook _copy({
    String? name,
    bool? isPinned,
    bool? isArchived,
    double? position,
  }) => Notebook(
    id: id,
    name: name ?? this.name,
    createdAt: createdAt,
    isPinned: isPinned ?? this.isPinned,
    isArchived: isArchived ?? this.isArchived,
    position: position ?? this.position,
    cover: cover,
  );

  static String _checkedName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('A notebook needs a name.');
    }
    return trimmed;
  }
}
