/// The room between two things that the owner put in order.
const placeGap = 1024.0;

/// Moves the thing at [from] in [list] to [to], counted as if it had already
/// been taken out. Returns the things to save: usually only the moved one, but
/// all of them when their places get too close together.
///
/// [list] must be in order of [placeOf]; smaller comes first.
List<T> movePlace<T>(
  List<T> list,
  int from,
  int to, {
  required double Function(T thing) placeOf,
  required T Function(T thing, double place) placeAt,
}) {
  final things = [...list];
  final moved = things.removeAt(from);
  final at = to.clamp(0, things.length);
  things.insert(at, moved);
  if (at == from) return const [];
  final before = at > 0 ? placeOf(things[at - 1]) : null;
  final after = at < things.length - 1 ? placeOf(things[at + 1]) : null;
  final place = switch ((before, after)) {
    (null, final next?) => next - placeGap,
    (final previous?, null) => previous + placeGap,
    (final previous?, final next?) => (previous + next) / 2,
    _ => placeOf(moved),
  };
  final fits =
      (before == null || place > before) && (after == null || place < after);
  if (fits) return [placeAt(moved, place)];
  return [
    for (final (index, thing) in things.indexed)
      placeAt(thing, index * placeGap),
  ];
}
