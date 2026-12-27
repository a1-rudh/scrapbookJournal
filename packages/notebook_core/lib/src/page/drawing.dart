import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../identity/entity_id.dart';
import 'placement.dart';

/// What a stroke was drawn with.
enum InkTool {
  /// A line that can get thicker with pressure.
  pen,

  /// A wide see-through line that goes over writing without hiding it.
  highlighter,
}

/// One point of a stroke, in the drawing box's own units: from its top left,
/// the same size as page units.
final class InkPoint {
  const InkPoint(this.x, this.y, [this.pressure = 0.5]);

  final double x;
  final double y;

  /// From 0 to 1. Devices that can't tell use 0.5.
  final double pressure;

  @override
  bool operator ==(Object other) =>
      other is InkPoint &&
      other.x == x &&
      other.y == y &&
      other.pressure == pressure;

  @override
  int get hashCode => Object.hash(x, y, pressure);
}

/// A line drawn in one go, kept as points so it stays editable
/// (PN-EDT-010, PN-EDT-011, PN-EDT-012).
final class Stroke {
  const Stroke({
    required this.tool,
    required this.colour,
    required this.width,
    required this.points,
  });

  final InkTool tool;

  /// As 0xAARRGGBB.
  final int colour;

  /// How thick the line is at middling pressure, in page units.
  final double width;
  final List<InkPoint> points;

  /// The smallest box around the line, its thickness included, as
  /// (left, top, right, bottom).
  (double, double, double, double) get bounds {
    var (left, top, right, bottom) = (
      double.infinity,
      double.infinity,
      double.negativeInfinity,
      double.negativeInfinity,
    );
    for (final point in points) {
      left = min(left, point.x);
      top = min(top, point.y);
      right = max(right, point.x);
      bottom = max(bottom, point.y);
    }
    final half = width;
    return (left - half, top - half, right + half, bottom + half);
  }

  /// Whether the line passes within [radius] of ([x], [y]), for the eraser.
  bool passesNear(double x, double y, double radius) {
    final reach = radius + width / 2;
    if (points.length == 1) {
      return _distance(x, y, points.single, points.single) <= reach;
    }
    for (var i = 1; i < points.length; i++) {
      if (_distance(x, y, points[i - 1], points[i]) <= reach) return true;
    }
    return false;
  }

  /// How far ([x], [y]) is from the segment from [a] to [b].
  static double _distance(double x, double y, InkPoint a, InkPoint b) {
    final dx = b.x - a.x;
    final dy = b.y - a.y;
    final length = dx * dx + dy * dy;
    final t = length == 0
        ? 0.0
        : (((x - a.x) * dx + (y - a.y) * dy) / length).clamp(0.0, 1.0);
    final px = a.x + t * dx - x;
    final py = a.y + t * dy - y;
    return sqrt(px * px + py * py);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Stroke &&
          other.tool == tool &&
          other.colour == colour &&
          other.width == width &&
          _sameList(other.points, points);

  @override
  int get hashCode => Object.hash(tool, colour, width, Object.hashAll(points));
}

/// A short piece of text in a drawing, such as a name on a diagram. It
/// belongs to the drawing and moves with it (owner's choice of 2026-12-27).
final class DrawingLabel {
  const DrawingLabel({
    required this.id,
    required this.x,
    required this.y,
    required this.text,
  });

  final EntityId id;

  /// Its top left, in the drawing box's own units.
  final double x;
  final double y;
  final String text;

  DrawingLabel moveTo(double newX, double newY) =>
      DrawingLabel(id: id, x: newX, y: newY, text: text);

  DrawingLabel withText(String value) =>
      DrawingLabel(id: id, x: x, y: y, text: value);

  @override
  bool operator ==(Object other) =>
      other is DrawingLabel &&
      other.id == id &&
      other.x == x &&
      other.y == y &&
      other.text == text;

  @override
  int get hashCode => Object.hash(id, x, y, text);
}

/// A box to draw in, on a scrapbook page (PN-EDT-007, PN-EDT-025).
///
/// Drawings live only in boxes (owner's choice of 2026-12-27, replacing
/// PN-EDT-022). Making the box bigger gives more room to draw; the drawing
/// keeps its size, and the box can't be made smaller than the drawing.
final class DrawingBox {
  const DrawingBox({
    required this.id,
    required this.placement,
    this.strokes = const [],
    this.labels = const [],
  });

  /// The box's own id (PN-DAT-025).
  final EntityId id;
  final Placement placement;
  final List<Stroke> strokes;
  final List<DrawingLabel> labels;

  /// The room kept around the drawing when the box is made smaller.
  static const margin = 8.0;

  /// The smallest the box can be and still show all of its strokes, as
  /// (width, height).
  (double, double) get smallestSize {
    var (right, bottom) = (Placement.minSize, Placement.minSize);
    for (final stroke in strokes) {
      final (_, _, strokeRight, strokeBottom) = stroke.bounds;
      right = max(right, strokeRight + margin);
      bottom = max(bottom, strokeBottom + margin);
    }
    return (right, bottom);
  }

  DrawingBox place(Placement value) =>
      DrawingBox(id: id, placement: value, strokes: strokes, labels: labels);

  DrawingBox withStrokes(List<Stroke> value) =>
      DrawingBox(id: id, placement: placement, strokes: value, labels: labels);

  DrawingBox withLabels(List<DrawingLabel> value) =>
      DrawingBox(id: id, placement: placement, strokes: strokes, labels: value);

  /// Resized by ([dx], [dy]) page units, never smaller than [smallestSize].
  ///
  /// Only the app knows how large labels are drawn, so it passes how far they
  /// reach as [labelsRight] and [labelsBottom].
  DrawingBox resizeBy(
    double dx,
    double dy, {
    double labelsRight = 0,
    double labelsBottom = 0,
  }) {
    final (width, height) = smallestSize;
    return place(
      placement.resizeBy(
        dx,
        dy,
        minWidth: max(width, labelsRight),
        minHeight: max(height, labelsBottom),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DrawingBox &&
      other.id == id &&
      other.placement == placement &&
      _sameList(other.strokes, strokes) &&
      _sameList(other.labels, labels);

  @override
  int get hashCode => Object.hash(
    id,
    placement,
    Object.hashAll(strokes),
    Object.hashAll(labels),
  );
}

bool _sameList(List<Object> a, List<Object> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Turns strokes into compact text and back, for an `ink` block's payload
/// (ADR-0010, PN-TBD-007).
///
/// Each stroke is a small JSON object whose points are packed as 32-bit
/// floats (x, y, pressure), little-endian, in base64. That is 16 characters a
/// point, against about 40 as plain JSON numbers.
abstract final class InkEncoding {
  static Map<String, Object?> encodeStroke(Stroke stroke) {
    final numbers = Float32List(stroke.points.length * 3);
    for (final (i, point) in stroke.points.indexed) {
      numbers[i * 3] = point.x;
      numbers[i * 3 + 1] = point.y;
      numbers[i * 3 + 2] = point.pressure;
    }
    return {
      'tool': stroke.tool.name,
      'colour': stroke.colour,
      'width': stroke.width,
      'points': base64Encode(_littleEndian(numbers)),
    };
  }

  /// The stroke in [json], or null if it can't be read. A tool this version
  /// doesn't know draws as a pen.
  static Stroke? decodeStroke(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final points = json['points'];
    final colour = json['colour'];
    final width = json['width'];
    if (points is! String || colour is! int || width is! num) return null;
    final Uint8List bytes;
    try {
      bytes = base64Decode(points);
    } on FormatException {
      return null;
    }
    if (bytes.isEmpty || bytes.length % 12 != 0) return null;
    final data = ByteData.sublistView(bytes);
    return Stroke(
      tool: InkTool.values.asNameMap()[json['tool']] ?? InkTool.pen,
      colour: colour,
      width: width.toDouble(),
      points: [
        for (var i = 0; i < bytes.length; i += 12)
          InkPoint(
            data.getFloat32(i, Endian.little),
            data.getFloat32(i + 4, Endian.little),
            data.getFloat32(i + 8, Endian.little),
          ),
      ],
    );
  }

  /// [stroke] with its numbers as they will be stored, so that a stroke
  /// read back equals the one saved.
  static Stroke rounded(Stroke stroke) {
    double f32(double value) => (Float32List(1)..[0] = value)[0];
    return Stroke(
      tool: stroke.tool,
      colour: stroke.colour,
      width: stroke.width,
      points: [
        for (final point in stroke.points)
          InkPoint(f32(point.x), f32(point.y), f32(point.pressure)),
      ],
    );
  }

  static Uint8List _littleEndian(Float32List numbers) {
    final data = ByteData(numbers.length * 4);
    for (var i = 0; i < numbers.length; i++) {
      data.setFloat32(i * 4, numbers[i], Endian.little);
    }
    return data.buffer.asUint8List();
  }
}
