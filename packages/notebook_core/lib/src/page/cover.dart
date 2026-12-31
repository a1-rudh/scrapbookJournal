import '../identity/entity_id.dart';

/// The picture on the card of a notebook or an entry (PN-UI-018).
///
/// The picture itself is kept whole (PN-DAT-020). A card shows as much of it
/// as fits, and [x] and [y] say which part.
final class Cover {
  /// Values outside -1 to 1 are moved to the nearest edge.
  Cover({required this.pictureId, double x = 0, double y = 0})
    : x = _within(x),
      y = _within(y);

  final EntityId pictureId;

  /// The part that shows when the picture is wider than the card: -1 is its
  /// left edge, 0 its middle and 1 its right edge.
  final double x;

  /// The same for a picture taller than the card: -1 is its top.
  final double y;

  static double _within(double value) =>
      value.isFinite ? value.clamp(-1, 1).toDouble() : 0;

  @override
  bool operator ==(Object other) =>
      other is Cover &&
      other.pictureId == pictureId &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(pictureId, x, y);
}
