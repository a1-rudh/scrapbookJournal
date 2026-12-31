import 'dart:math';

/// Where a box sits on a scrapbook page, in page units (ADR-0005).
///
/// The page is [pageWidth] units wide whatever the screen, so a page looks the
/// same on every device. [z] is the stacking order: higher is in front
/// (PN-EDT-009).
final class Placement {
  const Placement({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
    this.z = 0,
  });

  /// How wide every scrapbook page is.
  static const pageWidth = 800.0;

  /// The smallest a box can be made, so that it can still be grabbed.
  static const minSize = 48.0;

  final double x;
  final double y;
  final double width;

  /// Writing is always as tall as it needs to be. For writing, this is how
  /// tall it was when last shown on the whole page, so that one that has grown
  /// since can make room below it, or 0 if that isn't known.
  final double height;

  /// In degrees, clockwise, from 0 up to 360. The box turns around its
  /// centre.
  final double rotation;
  final int z;

  double get bottom => y + height;

  /// The same box moved by [dx] and [dy], kept on the page: never left of its
  /// edge, past its right edge or above its top.
  Placement moveBy(double dx, double dy) => _copy(
    x: (x + dx).clamp(0, pageWidth - width).toDouble(),
    y: (y + dy).clamp(0, double.infinity).toDouble(),
  );

  /// The same box with its right edge at [newWidth] from its left. With an
  /// [aspectRatio] (width over height), the height follows, as for pictures.
  Placement resizeTo(double newWidth, {double? aspectRatio}) {
    final width = newWidth.clamp(minSize, pageWidth - x).toDouble();
    return _copy(
      width: width,
      height: aspectRatio == null ? height : width / aspectRatio,
    );
  }

  /// The same box made [dx] wider and [dy] taller, but never smaller than
  /// [minWidth] by [minHeight] or [minSize], nor past the page's right edge.
  Placement resizeBy(
    double dx,
    double dy, {
    double minWidth = minSize,
    double minHeight = minSize,
  }) => _copy(
    width: (width + dx)
        .clamp(max(minSize, minWidth), max(pageWidth - x, minWidth))
        .toDouble(),
    height: (height + dy)
        .clamp(max(minSize, minHeight), double.infinity)
        .toDouble(),
  );

  Placement withZ(int value) => _copy(z: value);

  Placement withHeight(double value) => _copy(height: value);

  /// How close to a quarter turn a rotation snaps to it.
  static const snapDegrees = 5.0;

  /// The same box turned to [degrees] clockwise. Within [snapDegrees] of a
  /// quarter turn it snaps to it, so a picture can be put straight again.
  Placement rotateTo(double degrees) {
    var value = degrees % 360;
    final quarter = (value / 90).round() * 90.0;
    if ((value - quarter).abs() <= snapDegrees) value = quarter % 360;
    return _copy(rotation: value);
  }

  Placement _copy({
    double? x,
    double? y,
    double? width,
    double? height,
    double? rotation,
    int? z,
  }) => Placement(
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    rotation: rotation ?? this.rotation,
    z: z ?? this.z,
  );

  @override
  bool operator ==(Object other) =>
      other is Placement &&
      other.x == x &&
      other.y == y &&
      other.width == width &&
      other.height == height &&
      other.rotation == rotation &&
      other.z == z;

  @override
  int get hashCode => Object.hash(x, y, width, height, rotation, z);
}
