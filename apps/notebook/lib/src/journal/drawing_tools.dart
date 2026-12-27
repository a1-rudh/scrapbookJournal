import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import 'entry_draft.dart';

/// What drawing does at the moment.
enum DrawTool { pen, highlighter, eraser, label }

/// The drawing tools of an open entry: which tool, colour and thickness, and
/// what Undo and Redo do (owner's choices of 2026-12-28).
///
/// Only a stylus draws, unless [fingerDraws] is on, for trying drawing out on
/// a device without one. It is off each time an entry opens.
class DrawingTools extends ChangeNotifier {
  DrawingTools(this._draft);

  final EntryDraft _draft;

  DrawTool _tool = DrawTool.pen;
  DrawTool get tool => _tool;
  set tool(DrawTool value) {
    _tool = value;
    notifyListeners();
  }

  /// As 0xFFRRGGBB. The highlighter makes it see-through.
  int _colour = penColours.first.$1;
  int get colour => _colour;
  set colour(int value) {
    _colour = value | 0xFF000000;
    // A colour is for drawing with.
    if (_tool != DrawTool.highlighter) _tool = DrawTool.pen;
    notifyListeners();
  }

  /// 0, 1 or 2: thin, medium or thick.
  int _size = 1;
  int get size => _size;
  set size(int value) {
    _size = value;
    notifyListeners();
  }

  bool _fingerDraws = false;
  bool get fingerDraws => _fingerDraws;
  set fingerDraws(bool value) {
    _fingerDraws = value;
    notifyListeners();
  }

  /// The set colours, with their names.
  static const penColours = [
    (0xFF212121, 'Black'),
    (0xFF757575, 'Grey'),
    (0xFFD32F2F, 'Red'),
    (0xFFF57C00, 'Orange'),
    (0xFFFBC02D, 'Yellow'),
    (0xFF388E3C, 'Green'),
    (0xFF1976D2, 'Blue'),
    (0xFF7B1FA2, 'Purple'),
  ];

  static const _penWidths = [1.5, 3.0, 6.0];
  static const _highlighterWidths = [10.0, 18.0, 30.0];

  /// How see-through the highlighter is.
  static const _highlighterAlpha = 0x59;

  /// How far around the eraser's tip a stroke is caught, in page units.
  static const eraserRadius = 8.0;

  /// The kinds of pointer that draw now.
  Set<PointerDeviceKind> get drawingDevices => {
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    if (_fingerDraws) ...{PointerDeviceKind.touch, PointerDeviceKind.mouse},
  };

  /// What a new stroke looks like with the tools as they are.
  Stroke newStroke(List<InkPoint> points) {
    final isHighlighter = _tool == DrawTool.highlighter;
    return Stroke(
      tool: isHighlighter ? InkTool.highlighter : InkTool.pen,
      colour: isHighlighter
          ? (_colour & 0x00FFFFFF) | (_highlighterAlpha << 24)
          : _colour,
      width: (isHighlighter ? _highlighterWidths : _penWidths)[_size],
      points: points,
    );
  }

  /// How thick each size of the current tool is, for the toolbar.
  double widthOf(int size) =>
      (_tool == DrawTool.highlighter ? _highlighterWidths : _penWidths)[size];

  /// [drawing] as it is on the page now. A widget can be a frame behind, and
  /// two quick lines would then lose the first.
  DrawingBox current(DrawingBox drawing) =>
      _draft.layout.drawings.where((d) => d.id == drawing.id).firstOrNull ??
      drawing;

  final _undo = <(DrawingBox, DrawingBox)>[];
  final _redo = <(DrawingBox, DrawingBox)>[];

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  /// Puts [after] on the page in place of [before], as one step to undo.
  void change(DrawingBox before, DrawingBox after) {
    if (_draft.isDisposed) return;
    _undo.add((before, after));
    _redo.clear();
    _draft.layout = _draft.layout.updateDrawing(after);
    notifyListeners();
  }

  /// Shows the drawing as the eraser leaves it, while rubbing. When the rub
  /// ends, [change] records it as one step.
  void erasing(DrawingBox after) {
    if (_draft.isDisposed) return;
    _draft.layout = _draft.layout.updateDrawing(after);
  }

  /// Takes back the last line or label drawn, changed or rubbed out. Only the drawing changes:
  /// where its box is now stays as it is.
  void undo() => _step(_undo, _redo, (step) => step.$1);

  void redo() => _step(_redo, _undo, (step) => step.$2);

  void _step(
    List<(DrawingBox, DrawingBox)> from,
    List<(DrawingBox, DrawingBox)> to,
    DrawingBox Function((DrawingBox, DrawingBox)) pick,
  ) {
    if (from.isEmpty || _draft.isDisposed) return;
    final step = from.removeLast();
    to.add(step);
    final wanted = pick(step);
    final layout = _draft.layout;
    final now = layout.drawings.where((d) => d.id == wanted.id).firstOrNull;
    if (now != null) {
      _draft.layout = layout.updateDrawing(
        now.withStrokes(wanted.strokes).withLabels(wanted.labels),
      );
    }
    notifyListeners();
  }
}
