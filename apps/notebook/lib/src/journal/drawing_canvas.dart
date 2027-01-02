import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import 'drawing_tools.dart';

/// How labels are written. Their size doesn't follow the device's text size,
/// because they belong to the drawing.
const _labelStyle = TextStyle(
  fontSize: 16,
  height: 1.25,
  color: Color(0xFF212121),
);

/// The widest a label gets before it goes on to the next line.
const _labelMaxWidth = 240.0;

Size _labelSize(String text) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: _labelStyle),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: _labelMaxWidth);
  final size = painter.size;
  painter.dispose();
  return size;
}

Rect _labelRect(DrawingLabel label) =>
    Offset(label.x, label.y) & _labelSize(label.text);

/// How far right and down the labels of [drawing] reach, so that its box isn't
/// made smaller than them.
(double, double) labelsReach(DrawingBox drawing) {
  var (right, bottom) = (0.0, 0.0);
  for (final label in drawing.labels) {
    final rect = _labelRect(label);
    right = max(right, rect.right + DrawingBox.margin);
    bottom = max(bottom, rect.bottom + DrawingBox.margin);
  }
  return (right, bottom);
}

/// A label where it is in the drawing.
Widget _labelText(DrawingLabel label) => Positioned(
  key: ValueKey(label.id),
  left: label.x,
  top: label.y,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: _labelMaxWidth),
    child: Text(
      label.text,
      style: _labelStyle,
      textScaler: TextScaler.noScaling,
    ),
  ),
);

/// A drawing as it looks, without anything to draw with. For small pictures of
/// a page.
class DrawingPicture extends StatelessWidget {
  const DrawingPicture({required this.drawing, super.key});

  final DrawingBox drawing;

  @override
  Widget build(BuildContext context) => ClipRect(
    child: ColoredBox(
      color: DrawingCanvas.paper,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: InkPainter(drawing.strokes)),
          ),
          for (final label in drawing.labels) _labelText(label),
        ],
      ),
    ),
  );
}

/// The inside of a drawing box: shows its strokes and labels, and lets a
/// stylus draw, rub out and label (PN-EDT-010, PN-EDT-013, PN-EDT-015,
/// PN-EDT-025).
///
/// It is laid out at the box's size in page units; whatever shrinks or zooms
/// the page around it, points arrive in the box's own units.
class DrawingCanvas extends StatefulWidget {
  const DrawingCanvas({
    required this.drawing,
    required this.tools,
    required this.onChosen,
    super.key,
  });

  final DrawingBox drawing;
  final DrawingTools tools;

  /// Called when the box is tapped or drawn in, so that its toolbar shows.
  /// Scrolling past it with a finger doesn't choose it.
  final VoidCallback onChosen;

  /// The paper of a drawing box. It stays light in dark mode, so that ink
  /// looks the same everywhere.
  static const paper = Color(0xFFFDFCF8);

  @override
  State<DrawingCanvas> createState() => _DrawingCanvasState();
}

class _DrawingCanvasState extends State<DrawingCanvas> {
  /// The line being drawn, or null.
  List<InkPoint>? _live;
  int? _pointer;

  /// What the pointer that is down does.
  DrawTool _doing = DrawTool.pen;

  /// The drawing before the eraser started, so one rub is one Undo.
  DrawingBox? _beforeErasing;

  /// The label being moved, as it is shown now, and where in it the stylus
  /// holds it.
  DrawingLabel? _held;
  Offset _heldAt = Offset.zero;
  Offset _downAt = Offset.zero;
  bool _hasMoved = false;

  DrawingTools get _tools => widget.tools;
  DrawingBox get _now => _tools.current(widget.drawing);

  @override
  Widget build(BuildContext context) {
    final drawing = widget.drawing;
    final live = _live;
    return SizedBox(
      width: drawing.placement.width,
      height: drawing.placement.height,
      child: RawGestureDetector(
        gestures: {
          _ClaimDrawing: GestureRecognizerFactoryWithHandlers<_ClaimDrawing>(
            () => _ClaimDrawing(_tools),
            (_) {},
          ),
        },
        child: GestureDetector(
          onTap: widget.onChosen,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _down,
            onPointerMove: _move,
            onPointerUp: _up,
            onPointerCancel: _cancel,
            child: ClipRect(
              child: ColoredBox(
                color: DrawingCanvas.paper,
                child: Stack(
                  children: [
                    if (drawing.strokes.isEmpty &&
                        drawing.labels.isEmpty &&
                        live == null)
                      const Positioned.fill(child: _EmptyHint()),
                    // Kept apart from the line being drawn, so that a full
                    // drawing isn't painted again at every movement.
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: InkPainter(drawing.strokes),
                        ),
                      ),
                    ),
                    for (final label in drawing.labels)
                      _labelText(label.id == _held?.id ? _held! : label),
                    if (live != null)
                      Positioned.fill(
                        child: CustomPaint(
                          painter: InkPainter([_tools.newStroke(live)]),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static double _pressureOf(PointerEvent event) {
    // Mice and fingers can't tell pressure; use the middle.
    final range = event.pressureMax - event.pressureMin;
    if (event.kind != PointerDeviceKind.stylus || range <= 0) return 0.5;
    return ((event.pressure - event.pressureMin) / range).clamp(0.0, 1.0);
  }

  /// Where the pointer is, kept inside the box.
  InkPoint _point(PointerEvent event) {
    final placement = widget.drawing.placement;
    return InkPoint(
      event.localPosition.dx.clamp(0.0, placement.width),
      event.localPosition.dy.clamp(0.0, placement.height),
      _pressureOf(event),
    );
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null || !_tools.drawingDevices.contains(event.kind)) {
      return;
    }
    widget.onChosen();
    _pointer = event.pointer;
    // The other end of a stylus rubs out, like a pencil's eraser.
    _doing = event.kind == PointerDeviceKind.invertedStylus
        ? DrawTool.eraser
        : _tools.tool;
    switch (_doing) {
      case DrawTool.eraser:
        _beforeErasing = _now;
        _erase(event);
      case DrawTool.label:
        _downAt = event.localPosition;
        _hasMoved = false;
        final held = _labelAt(event.localPosition);
        setState(() => _held = held);
        if (held != null) {
          _heldAt = event.localPosition - Offset(held.x, held.y);
        }
      case DrawTool.pen || DrawTool.highlighter:
        setState(() => _live = [_point(event)]);
    }
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    switch (_doing) {
      case DrawTool.eraser:
        _erase(event);
      case DrawTool.label:
        if ((event.localPosition - _downAt).distance > kTouchSlop) {
          _hasMoved = true;
        }
        final held = _held;
        if (held == null || !_hasMoved) return;
        final to = event.localPosition - _heldAt;
        setState(() => _held = _inside(held.moveTo(to.dx, to.dy)));
      case DrawTool.pen || DrawTool.highlighter:
        setState(() => _live = [...?_live, _point(event)]);
    }
  }

  void _up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    switch (_doing) {
      case DrawTool.eraser:
        _finishErasing();
      case DrawTool.label:
        final held = _held;
        setState(() => _held = null);
        if (!_hasMoved) {
          unawaited(_writeLabel(held, event.localPosition));
        } else if (held != null) {
          final now = _now;
          _tools.change(
            now,
            now.withLabels([
              for (final label in now.labels)
                label.id == held.id ? held : label,
            ]),
          );
        }
      case DrawTool.pen || DrawTool.highlighter:
        final points = _live;
        setState(() => _live = null);
        if (points == null) return;
        final now = _now;
        final stroke = InkEncoding.rounded(_tools.newStroke(points));
        _tools.change(now, now.withStrokes([...now.strokes, stroke]));
    }
  }

  /// The device took the touch back, for example because it was a palm. A
  /// line or move that isn't finished is dropped.
  void _cancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    if (_doing == DrawTool.eraser) _finishErasing();
    setState(() {
      _live = null;
      _held = null;
    });
  }

  /// Takes away every stroke and label under the eraser.
  void _erase(PointerEvent event) {
    final p = event.localPosition;
    final now = _now;
    final strokes = [
      for (final stroke in now.strokes)
        if (!stroke.passesNear(p.dx, p.dy, DrawingTools.eraserRadius)) stroke,
    ];
    final labels = [
      for (final label in now.labels)
        if (!_labelRect(label).contains(p)) label,
    ];
    if (strokes.length == now.strokes.length &&
        labels.length == now.labels.length) {
      return;
    }
    _tools.erasing(now.withStrokes(strokes).withLabels(labels));
  }

  /// Records what was rubbed out as one step to undo.
  void _finishErasing() {
    final before = _beforeErasing;
    _beforeErasing = null;
    final now = _now;
    if (before != null && before != now) _tools.change(before, now);
  }

  /// The label at [point], the one in front first. A little around it counts
  /// too, as labels are small.
  DrawingLabel? _labelAt(Offset point) => _now.labels.reversed
      .where((label) => _labelRect(label).inflate(6).contains(point))
      .firstOrNull;

  /// [label] moved, if needed, to lie inside the box.
  DrawingLabel _inside(DrawingLabel label) {
    final size = _labelSize(label.text);
    final placement = widget.drawing.placement;
    return label.moveTo(
      label.x.clamp(0.0, max(0.0, placement.width - size.width)),
      label.y.clamp(0.0, max(0.0, placement.height - size.height)),
    );
  }

  /// Asks for the text of [old], or of a new label at [point].
  Future<void> _writeLabel(DrawingLabel? old, Offset point) async {
    final text = await showDialog<String>(
      context: context,
      builder: (context) => _LabelDialog(text: old?.text ?? ''),
    );
    if (text == null || !mounted) return;
    final now = _now;
    final others = [
      for (final label in now.labels)
        if (label.id != old?.id) label,
    ];
    final trimmed = text.trim();
    if (trimmed == (old?.text ?? '')) return;
    _tools.change(
      now,
      now.withLabels([
        ...others,
        if (trimmed.isNotEmpty)
          _inside(
            old?.withText(trimmed) ??
                DrawingLabel(
                  id: EntityId.generate(),
                  x: point.dx,
                  y: point.dy,
                  text: trimmed,
                ),
          ),
      ]),
    );
  }
}

/// Says what an empty box is for. It isn't part of the drawing.
class _EmptyHint extends StatelessWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context) => const Center(
    // Shrinks rather than overflows when the box is made small.
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Icon(Icons.draw_outlined, color: _colour, size: 28),
          Text('Draw here', style: TextStyle(color: _colour, fontSize: 24)),
        ],
      ),
    ),
  );

  // Large, because a phone shrinks the whole box. The paper is light in dark mode too.
  static const _colour = Color(0xFF6B6B6B);
}

/// Asks for a label's text. Returns the new text, empty to remove the label,
/// or null to leave it as it is.
class _LabelDialog extends StatefulWidget {
  const _LabelDialog({required this.text});

  final String text;

  @override
  State<_LabelDialog> createState() => _LabelDialogState();
}

class _LabelDialogState extends State<_LabelDialog> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.text.isEmpty ? 'Add a label' : 'Change the label'),
    content: TextField(
      controller: _text,
      autofocus: true,
      maxLength: 100,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(labelText: 'Label'),
      onSubmitted: (text) => Navigator.pop(context, text),
    ),
    actions: [
      if (widget.text.isNotEmpty)
        TextButton(
          onPressed: () => Navigator.pop(context, ''),
          child: const Text('Remove label'),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _text.text),
        child: const Text('Save'),
      ),
    ],
  );
}

/// Wins the gesture as soon as a drawing pointer touches, so that the page
/// doesn't scroll while drawing.
class _ClaimDrawing extends OneSequenceGestureRecognizer {
  _ClaimDrawing(this._tools);

  final DrawingTools _tools;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      _tools.drawingDevices.contains(event.kind) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'draw';
}

/// Paints strokes. A pen line gets thicker with pressure; a highlighter is
/// one see-through line of even width.
class InkPainter extends CustomPainter {
  InkPainter(this.strokes);

  final List<Stroke> strokes;

  /// How much thicker a pen line is at [pressure] than at middling
  /// pressure.
  static double thickness(double pressure) => 0.4 + 1.2 * pressure;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      _paint(canvas, stroke);
    }
  }

  static void _paint(Canvas canvas, Stroke stroke) {
    final points = stroke.points;
    if (points.isEmpty) return;
    final paint = Paint()
      ..color = Color(stroke.colour)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final first = points.first;
    if (points.length == 1) {
      canvas.drawCircle(
        Offset(first.x, first.y),
        stroke.width * thickness(first.pressure) / 2,
        paint..style = PaintingStyle.fill,
      );
      return;
    }
    final isEven =
        stroke.tool == InkTool.highlighter ||
        points.every((point) => point.pressure == first.pressure);
    if (isEven) {
      final path = Path()..moveTo(first.x, first.y);
      // Through the middle of each pair of points, for a smooth line.
      for (var i = 1; i < points.length - 1; i++) {
        final a = points[i];
        final b = points[i + 1];
        path.quadraticBezierTo(a.x, a.y, (a.x + b.x) / 2, (a.y + b.y) / 2);
      }
      path.lineTo(points.last.x, points.last.y);
      paint.strokeWidth = stroke.tool == InkTool.highlighter
          ? stroke.width
          : stroke.width * thickness(first.pressure);
      canvas.drawPath(path, paint);
      return;
    }
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1];
      final b = points[i];
      paint.strokeWidth =
          stroke.width * thickness(max(0, (a.pressure + b.pressure) / 2));
      canvas.drawLine(Offset(a.x, a.y), Offset(b.x, b.y), paint);
    }
  }

  @override
  bool shouldRepaint(InkPainter old) => !identical(old.strokes, strokes);
}
