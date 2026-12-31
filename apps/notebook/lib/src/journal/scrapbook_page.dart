import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../covers/cover_dialog.dart';
import 'box_controllers.dart';
import 'drawing_canvas.dart';
import 'drawing_tools.dart';
import 'entry_draft.dart';
import 'page_photo.dart';
import 'text_box_field.dart';

/// An entry's page as a scrapbook: the writing and the pictures are boxes to
/// move, resize and stack (PN-EDT-007, PN-EDT-008, PN-EDT-009).
///
/// The page is [Placement.pageWidth] units wide. It is shown at [scale], or
/// shrunk to fit the space when [scale] is null. Pinching with two fingers
/// zooms it, from fitted up to [maxScale]; it scrolls sideways when it doesn't
/// fit.
///
/// Boxes are moved and resized with their handles, which work with a finger
/// as well as a mouse. With a mouse a picture can also be dragged by itself;
/// with a finger, dragging the page scrolls it.
class ScrapbookPage extends StatefulWidget {
  const ScrapbookPage({
    required this.draft,
    required this.writing,
    required this.scale,
    required this.onZoom,
    required this.onPinch,
    required this.selected,
    required this.onSelect,
    required this.tools,
    required this.onFillSpot,
    super.key,
  });

  final EntryDraft draft;

  /// Chooses the picture for a spot that waits for one.
  final ValueChanged<EntityId> onFillSpot;

  /// The pen, colours and Undo for drawing boxes.
  final DrawingTools tools;

  /// The entry's own writing, in the given look.
  final Widget Function(BoxStyle style) writing;

  /// How big the page is shown: 1 is actual size. Null fits it to the space.
  final double? scale;

  /// Called while pinching, with the new scale, or null for fitted.
  final ValueChanged<double?> onZoom;

  /// Called with true when a pinch starts and false when it ends, so that the
  /// page around can stop scrolling meanwhile.
  final ValueChanged<bool> onPinch;

  /// The most a page can be zoomed in.
  static const maxScale = 2.0;

  /// The picture whose handles show, or the text box just added, or null.
  final EntityId? selected;
  final ValueChanged<EntityId?> onSelect;

  @override
  State<ScrapbookPage> createState() => ScrapbookPageState();
}

class ScrapbookPageState extends State<ScrapbookPage> {
  /// Room below the lowest box, to drag things further down.
  static const _roomBelow = 200.0;
  static const _minHeight = 480.0;

  /// The frames of the pictures and text boxes, to find them on the screen.
  final _keys = <EntityId, GlobalKey>{};
  final _writingKey = GlobalKey();
  final _pageKey = GlobalKey();

  /// The text of each text box while it is written.
  late final _controllers = BoxControllers(widget.draft);
  final _sideways = ScrollController();

  /// The last tap, to notice a double tap on an empty part of the page.
  Offset? _downAt;
  Duration _downTime = Duration.zero;
  Offset? _lastTapAt;
  Duration? _lastTapTime;

  /// The scale that fits the page to the space, from the last layout.
  double _fit = 1;

  /// Where each finger on the page is, on the screen.
  final _touches = <int, Offset>{};
  double? _pinchStartDistance;
  double _pinchStartScale = 1;
  bool get _isPinching => _pinchStartDistance != null;

  double get _scale => widget.scale ?? _fit;

  EntryDraft get _draft => widget.draft;
  PageLayout get _layout => _draft.layout;

  /// How tall each text box was when last laid out, by id (null for the
  /// writing), so that one that grows can make room below it.
  final _heights = <EntityId?, double>{};

  void _laidOut(EntityId? id, double height) {
    if (_draft.isDisposed) return;
    final placement = id == null
        ? _layout.writing
        : _layout.boxes.where((box) => box.id == id).firstOrNull?.placement;
    if (placement == null) return;
    var old = _heights[id];
    _heights[id] = height;
    if (old == null && placement.height > 0) {
      // Shown for the first time since it was opened. It may have been written
      // in as a column on a phone meanwhile, where nothing makes room. Fonts
      // differ a little between devices, so less than a line is no reason to
      // move anything.
      final grown = height - placement.height;
      old = grown < _oneLine ? height : placement.height;
    }
    if (old != null && height > old) _makeRoom(placement, old, height);
    if (height != placement.height) _draft.noteHeight(id, height);
  }

  /// Less than the height of a line of writing in any look.
  static const _oneLine = 20.0;

  void _makeRoom(Placement placement, double old, double height) {
    final layout = _layout.makeRoomBelow(
      left: placement.x,
      right: placement.x + placement.width,
      top: placement.y,
      oldBottom: placement.y + old,
      newBottom: placement.y + height,
    );
    if (!identical(layout, _layout)) _draft.makeRoom(layout);
  }

  @override
  void initState() {
    super.initState();
    // The first picture makes the page, so it is already chosen.
    _reveal(widget.selected);
  }

  @override
  void didUpdateWidget(ScrapbookPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected) _reveal(widget.selected);
  }

  /// Scrolls to the chosen picture, which may be below the screen when it was
  /// just added.
  void _reveal(EntityId? selected) {
    if (selected == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _keys[selected]?.currentContext;
      if (box != null && box.mounted) {
        unawaited(
          Scrollable.ensureVisible(
            box,
            alignment: 0.5,
            duration: const Duration(milliseconds: 300),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _sideways.dispose();
    _controllers.dispose();
    super.dispose();
  }

  /// The page with every box as tall as it is drawn now. The stored heights can
  /// be missing or old.
  PageLayout measuredLayout() => _heights.entries.fold(
    _layout,
    (layout, measured) => layout.withHeight(measured.key, measured.value),
  );

  /// How far down the lowest writing reaches, in page units, so that
  /// something new can go below it.
  double textBottom() {
    double bottomOf(GlobalKey key, Placement placement) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return placement.y;
      return placement.y + box.size.height - 2 * _BoxFrame.marginAt(_scale);
    }

    return [
      bottomOf(_writingKey, _layout.writing!),
      for (final box in _layout.boxes)
        if (_keys[box.id] case final key?) bottomOf(key, box.placement),
    ].fold(0, max);
  }

  /// Where a box is on the page, in page units, as it is drawn now.
  Rect? _drawn(GlobalKey key, Placement placement) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    final margin = _BoxFrame.marginAt(_scale);
    return Rect.fromLTWH(
      placement.x - margin,
      placement.y - margin,
      box.size.width,
      box.size.height,
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      _fit = min(1.0, constraints.maxWidth / Placement.pageWidth);
      final scale = _scale;
      // Always inside a sideways scroll view, even when it fits, so that
      // zooming never rebuilds the page and the cursor stays where it is.
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _fingerDown,
        onPointerMove: _fingerMove,
        onPointerUp: _fingerUp,
        onPointerCancel: _fingerUp,
        child: SingleChildScrollView(
          controller: _sideways,
          scrollDirection: Axis.horizontal,
          physics: _isPinching ? const NeverScrollableScrollPhysics() : null,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: Placement.pageWidth * scale,
                child: FittedBox(
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: Placement.pageWidth,
                    child: _boxes(context, scale),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  void _fingerDown(PointerDownEvent event) {
    _downAt = event.position;
    _downTime = event.timeStamp;
    if (event.kind != PointerDeviceKind.touch) return;
    _touches[event.pointer] = event.position;
    if (_touches.length == 2) {
      setState(() {
        _pinchStartDistance = _spread();
        _pinchStartScale = _scale;
      });
      widget.onPinch(true);
    }
  }

  void _fingerMove(PointerMoveEvent event) {
    if (!_touches.containsKey(event.pointer)) return;
    _touches[event.pointer] = event.position;
    final start = _pinchStartDistance;
    if (start == null || start < 1 || _touches.length < 2) return;
    final next = (_pinchStartScale * _spread() / start)
        .clamp(_fit, max(_fit, ScrapbookPage.maxScale))
        .toDouble();
    final fingers = _touches.values.take(2).toList();
    _zoomTo(next, around: (fingers[0] + fingers[1]) / 2);
  }

  void _fingerUp(PointerEvent event) {
    if (event is PointerUpEvent && !_isPinching) _tapped(event);
    _touches.remove(event.pointer);
    if (_isPinching && _touches.length < 2) {
      setState(() => _pinchStartDistance = null);
      widget.onPinch(false);
    }
  }

  /// Notices a double tap or double click. On an empty part of the page it
  /// starts a text box there (owner's choice of 2026-12-27).
  ///
  /// It listens to the pointer instead of using a gesture detector, which
  /// would take double taps away from the writing, where they choose a word.
  void _tapped(PointerUpEvent event) {
    final downAt = _downAt;
    final isTap =
        downAt != null &&
        (event.position - downAt).distance < kTouchSlop &&
        event.timeStamp - _downTime < kLongPressTimeout;
    if (!isTap) return;
    final lastAt = _lastTapAt;
    final lastTime = _lastTapTime;
    if (lastAt != null &&
        lastTime != null &&
        event.timeStamp - lastTime < kDoubleTapTimeout &&
        (event.position - lastAt).distance < kDoubleTapSlop) {
      _lastTapTime = null;
      _addBoxAt(event.position);
    } else {
      _lastTapAt = event.position;
      _lastTapTime = event.timeStamp;
    }
  }

  void _addBoxAt(Offset onScreen) {
    final page = _pageKey.currentContext?.findRenderObject();
    if (page is! RenderBox) return;
    final point = page.globalToLocal(onScreen);
    final taken = [
      _drawn(_writingKey, _layout.writing!),
      for (final box in _layout.boxes)
        if (_keys[box.id] case final key?) _drawn(key, box.placement),
      for (final placement in [
        for (final piece in _layout.pictures) piece.placement,
        for (final drawing in _layout.drawings) drawing.placement,
      ])
        Rect.fromLTWH(
          placement.x,
          placement.y,
          placement.width,
          placement.height,
          // The handles stick out this far.
        ).inflate(_BoxFrame.marginAt(_scale)),
    ];
    if (taken.any((rect) => rect != null && rect.contains(point))) return;
    if (point.dx < 0 || point.dx > Placement.pageWidth || point.dy < 0) return;
    _draft.layout = _layout.withTextBox(
      textBottom: 0,
      at: (x: point.dx - 16, y: point.dy - 16),
    );
    widget.onSelect(_layout.boxes.last.id);
  }

  /// How far apart the first two fingers are.
  double _spread() {
    final fingers = _touches.values.take(2).toList();
    return (fingers[0] - fingers[1]).distance;
  }

  /// Zooms so that the point under [around] (on the screen) stays put.
  void _zoomTo(double next, {required Offset around}) {
    final old = _scale;
    if ((next - old).abs() < 0.001) return;
    final box = context.findRenderObject()! as RenderBox;
    final point = box.globalToLocal(around);
    final ratio = next / old;
    widget.onZoom((next - _fit).abs() < 0.01 ? null : next);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_sideways.hasClients) {
        final sideways = _sideways.position;
        sideways.jumpTo(
          ((sideways.pixels + point.dx) * ratio - point.dx).clamp(
            sideways.minScrollExtent,
            sideways.maxScrollExtent,
          ),
        );
      }
      if (Scrollable.maybeOf(context)?.position case final down?) {
        down.jumpTo(
          (down.pixels + point.dy * (ratio - 1)).clamp(
            down.minScrollExtent,
            down.maxScrollExtent,
          ),
        );
      }
    });
  }

  Widget _boxes(BuildContext context, double scale) {
    final writing = _layout.writing!;
    final pictures = _layout.pictures;
    final textBoxes = _layout.boxes;
    final drawings = _layout.drawings;
    final lowest = [
      for (final piece in pictures) piece.placement.bottom,
      for (final drawing in drawings) drawing.placement.bottom,
    ].fold(0.0, max);
    final boxes = <(int, Widget)>[
      (writing.z, _writingBox(writing, scale)),
      for (final box in textBoxes) (box.placement.z, _textBox(box, scale)),
      for (final piece in pictures)
        (piece.placement.z, _pictureBox(piece, scale)),
      for (final drawing in drawings)
        (drawing.placement.z, _drawingBox(drawing, scale)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final ids = {
      for (final box in textBoxes) box.id,
      for (final piece in pictures) piece.id,
      for (final drawing in drawings) drawing.id,
    };
    _keys.removeWhere((id, _) => !ids.contains(id));
    _controllers.keepOnly(ids);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => widget.onSelect(null),
      child: Stack(
        key: _pageKey,
        clipBehavior: Clip.none,
        children: [
          // Makes the page tall enough for the lowest picture. Each text box
          // makes it tall enough for itself.
          SizedBox(
            width: Placement.pageWidth,
            height: max(_minHeight, lowest + _roomBelow),
          ),
          for (final (_, box) in boxes) box,
        ],
      ),
    );
  }

  /// A box of writing. It is not positioned, so that the page grows with it.
  Widget _writingFrame({
    required Key key,
    required Placement placement,
    required double scale,
    required String name,
    required void Function(Placement Function(Placement now)) change,
    required List<_Option> options,
    required Widget child,
  }) {
    final margin = _BoxFrame.marginAt(scale);
    return Padding(
      key: key is GlobalKey ? null : key,
      padding: EdgeInsets.only(left: placement.x, top: placement.y, bottom: 48),
      child: Transform.translate(
        offset: Offset(-margin, -margin),
        child: SizedBox(
          width: placement.width + 2 * margin,
          child: _BoxFrame(
            key: key is GlobalKey ? key : null,
            name: name,
            scale: scale,
            isSelected: true,
            isFaint: true,
            onMove: (dx, dy) => change((now) => now.moveBy(dx, dy)),
            onResize: (delta) =>
                change((now) => now.resizeTo(now.width + delta.dx)),
            options: options,
            child: child,
          ),
        ),
      ),
    );
  }

  /// The menu items that choose a text box's look and name.
  List<_Option> _styleOptions(BoxStyle style, ValueChanged<BoxStyle> restyle) =>
      [
        for (final (look, label, icon) in boxLooks)
          (
            label,
            look == style.look ? Icons.check : icon,
            () => restyle(style.withLook(look)),
          ),
        if (style.look == BoxLook.code)
          (
            switch (style.language) {
              final language? => 'Language: ${language.title}',
              null => 'Choose language',
            },
            Icons.data_object,
            () => unawaited(_chooseLanguage(style, restyle)),
          ),
        (
          'Colour',
          Icons.palette_outlined,
          () => unawaited(_chooseColour(style, restyle)),
        ),
        (
          style.label.isEmpty ? 'Name the box' : 'Rename the box',
          Icons.label_outline,
          () => unawaited(_rename(style, restyle)),
        ),
      ];

  Future<void> _rename(BoxStyle style, ValueChanged<BoxStyle> restyle) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(name: style.label),
    );
    if (name != null && mounted && !_draft.isDisposed) {
      restyle(style.withLabel(name));
    }
  }

  Future<void> _chooseColour(
    BoxStyle style,
    ValueChanged<BoxStyle> restyle,
  ) async {
    final chosen = await showDialog<({BoxColour? colour})>(
      context: context,
      builder: (context) => _ColourDialog(style: style),
    );
    if (chosen != null && mounted && !_draft.isDisposed) {
      restyle(style.withColour(chosen.colour));
    }
  }

  Future<void> _chooseLanguage(
    BoxStyle style,
    ValueChanged<BoxStyle> restyle,
  ) async {
    final chosen = await showDialog<({CodeLanguage? language})>(
      context: context,
      builder: (context) => _LanguageDialog(current: style.language),
    );
    if (chosen != null && mounted && !_draft.isDisposed) {
      restyle(style.withLanguage(chosen.language));
    }
  }

  Widget _writingBox(Placement writing, double scale) => _writingFrame(
    key: _writingKey,
    placement: writing,
    scale: scale,
    name: 'writing',
    change: (to) => _draft.layout = _layout.placeWriting(to(_layout.writing!)),
    options: [
      ..._styleOptions(
        _layout.writingStyle,
        (style) => _draft.layout = _layout.styleWriting(style),
      ),
      (
        'Bring to front',
        Icons.flip_to_front,
        () => _draft.layout = _layout.bringToFront(null),
      ),
      (
        'Send to back',
        Icons.flip_to_back,
        () => _draft.layout = _layout.sendToBack(null),
      ),
    ],
    child: _HeightWatcher(
      onChanged: (height) => _laidOut(null, height),
      child: widget.writing(_layout.writingStyle),
    ),
  );

  Widget _textBox(TextBox box, double scale) {
    final key = _keys.putIfAbsent(box.id, GlobalKey.new);
    TextBox current() =>
        _layout.boxes.firstWhere((b) => b.id == box.id, orElse: () => box);
    final controller = _controllers.of(box);
    return KeyedSubtree(
      key: ValueKey(box.id),
      child: _writingFrame(
        key: key,
        placement: box.placement,
        scale: scale,
        name: 'text box',
        change: (to) {
          final now = current();
          _draft.layout = _layout.updateBox(now.place(to(now.placement)));
        },
        options: [
          ..._styleOptions(
            box.style,
            (style) =>
                _draft.layout = _layout.updateBox(current().withStyle(style)),
          ),
          (
            'Bring to front',
            Icons.flip_to_front,
            () => _draft.layout = _layout.bringToFront(box.id),
          ),
          (
            'Send to back',
            Icons.flip_to_back,
            () => _draft.layout = _layout.sendToBack(box.id),
          ),
          ('Remove box', Icons.delete_outline, () => _removeBox(current())),
        ],
        child: _HeightWatcher(
          onChanged: (height) => _laidOut(box.id, height),
          child: TextBoxField(
            controller: controller,
            style: box.style,
            minLines: 2,
            // A box just added is ready for writing.
            autofocus: widget.selected == box.id && box.text.isEmpty,
          ),
        ),
      ),
    );
  }

  /// Takes the text box off the page, with Undo.
  void _removeBox(TextBox box) {
    widget.onSelect(null);
    _draft.layout = _layout.removeBox(box.id);
    _undoable('Text box removed', () => _draft.layout.restoreBox(box));
  }

  void _undoable(String message, PageLayout Function() undo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!_draft.isDisposed) _draft.layout = undo();
            },
          ),
        ),
      );
  }

  Widget _pictureBox(PicturePiece piece, double scale) {
    final placement = piece.placement;
    final isSelected = widget.selected == piece.id;
    final key = _keys.putIfAbsent(piece.id, GlobalKey.new);
    final margin = _BoxFrame.marginAt(scale);

    PicturePiece current() => _layout.pictures.firstWhere(
      (p) => p.id == piece.id,
      orElse: () => piece,
    );
    void move(double dx, double dy) {
      final now = current();
      _draft.layout = _layout.updatePiece(
        now.place(now.placement.moveBy(dx, dy)),
      );
    }

    final turn = placement.rotation * pi / 180;
    return Positioned(
      key: ValueKey(piece.id),
      left: placement.x - margin,
      top: placement.y - margin,
      width: placement.width + 2 * margin,
      height: placement.height + 2 * margin,
      child: Transform.rotate(
        angle: turn,
        child: _BoxFrame(
          key: key,
          name: 'picture',
          scale: scale,
          isSelected: isSelected,
          onMove: move,
          onResize: (delta) {
            final now = current();
            // Along the picture's own width, however it is turned.
            final along = delta.dx * cos(turn) + delta.dy * sin(turn);
            _draft.layout = _layout.updatePiece(
              now.place(
                now.placement.resizeTo(
                  now.placement.width + along,
                  aspectRatio: now.aspectRatio,
                ),
              ),
            );
          },
          onRotate: (onScreen) {
            final frame = key.currentContext?.findRenderObject();
            if (frame is! RenderBox) return;
            final centre = frame.localToGlobal(frame.size.center(Offset.zero));
            final towards = onScreen - centre;
            // The handle is at the bottom left, 135 degrees round from the
            // right when the picture is straight.
            final degrees = atan2(towards.dy, towards.dx) * 180 / pi - 135;
            final now = current();
            _draft.layout = _layout.updatePiece(
              now.place(now.placement.rotateTo(degrees)),
            );
          },
          options: [
            (
              'Bring to front',
              Icons.flip_to_front,
              () => _draft.layout = _layout.bringToFront(piece.id),
            ),
            (
              'Send to back',
              Icons.flip_to_back,
              () => _draft.layout = _layout.sendToBack(piece.id),
            ),
            if (piece.pictureId case final pictureId?)
              (
                'Use as cover',
                Icons.wallpaper_outlined,
                () => unawaited(_useAsCover(pictureId)),
              )
            else
              (
                'Choose a picture',
                Icons.add_photo_alternate_outlined,
                () => widget.onFillSpot(piece.id),
              ),
            ('Remove from page', Icons.delete_outline, () => _remove(piece)),
          ],
          // Any touch or click chooses the picture and shows its handles. On an
          // empty spot it also asks for the picture.
          child: GestureDetector(
            onTap: () {
              widget.onSelect(piece.id);
              if (piece.isSpot) widget.onFillSpot(piece.id);
            },
            child: GestureDetector(
              // A finger drags the page instead, so that it can scroll.
              supportedDevices: const {PointerDeviceKind.mouse},
              onPanStart: (_) => widget.onSelect(piece.id),
              onPanUpdate: (details) =>
                  move(details.delta.dx / scale, details.delta.dy / scale),
              child: PagePhoto(
                pages: _draft.data.pages,
                piece: piece,
                pixelsWide: placement.width * scale,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Puts a picture on the entry's card, after it is positioned (PN-UI-018).
  Future<void> _useAsCover(EntityId pictureId) async {
    final chosen = await askForEntryCover(
      context,
      _draft.data,
      current: _draft.cover,
      picture: pictureId,
    );
    if (chosen != null && !_draft.isDisposed) _draft.cover = chosen.cover;
  }

  /// A box to draw in. A stylus draws in it; its handles move and resize it,
  /// and making it bigger gives more room without changing the drawing.
  Widget _drawingBox(DrawingBox drawing, double scale) {
    final placement = drawing.placement;
    final key = _keys.putIfAbsent(drawing.id, GlobalKey.new);
    final margin = _BoxFrame.marginAt(scale);
    DrawingBox current() => _layout.drawings.firstWhere(
      (d) => d.id == drawing.id,
      orElse: () => drawing,
    );
    final colors = Theme.of(context).colorScheme;
    return Positioned(
      key: ValueKey(drawing.id),
      left: placement.x - margin,
      top: placement.y - margin,
      width: placement.width + 2 * margin,
      height: placement.height + 2 * margin,
      child: _BoxFrame(
        key: key,
        name: 'drawing',
        scale: scale,
        isSelected: widget.selected == drawing.id,
        onMove: (dx, dy) {
          final now = current();
          _draft.layout = _layout.updateDrawing(
            now.place(now.placement.moveBy(dx, dy)),
          );
        },
        onResize: (delta) {
          final now = current();
          final (right, bottom) = labelsReach(now);
          _draft.layout = _layout.updateDrawing(
            now.resizeBy(
              delta.dx,
              delta.dy,
              labelsRight: right,
              labelsBottom: bottom,
            ),
          );
        },
        options: [
          (
            'Bring to front',
            Icons.flip_to_front,
            () => _draft.layout = _layout.bringToFront(drawing.id),
          ),
          (
            'Send to back',
            Icons.flip_to_back,
            () => _draft.layout = _layout.sendToBack(drawing.id),
          ),
          (
            'Remove drawing',
            Icons.delete_outline,
            () => _removeDrawing(current()),
          ),
        ],
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border.all(color: colors.outlineVariant, width: 1 / scale),
          ),
          child: DrawingCanvas(
            drawing: drawing,
            tools: widget.tools,
            onChosen: () => widget.onSelect(drawing.id),
          ),
        ),
      ),
    );
  }

  /// Takes the drawing box off the page, with Undo.
  void _removeDrawing(DrawingBox drawing) {
    widget.onSelect(null);
    _draft.layout = _layout.removeDrawing(drawing.id);
    _undoable('Drawing removed', () => _draft.layout.restoreDrawing(drawing));
  }

  /// Takes the picture off the page, with Undo. The picture itself is kept
  /// (PN-DAT-023).
  void _remove(PicturePiece piece) {
    widget.onSelect(null);
    _draft.layout = _layout.removePiece(piece.id);
    _undoable(
      'Picture removed from the page',
      () => _draft.layout.restorePiece(piece),
    );
  }
}

typedef _Option = (String label, IconData icon, VoidCallback onSelected);

/// A box on the page with its handles: move at the top left, options at the
/// top right and resize at the bottom right.
///
/// The frame is [marginAt] larger than the box on every side, so that the
/// handles on its corners lie wholly inside it. Flutter ignores touches
/// outside a box, so a handle sticking out could only be touched on its
/// inner quarter.
class _BoxFrame extends StatelessWidget {
  const _BoxFrame({
    required this.name,
    required this.scale,
    required this.isSelected,
    required this.onMove,
    required this.onResize,
    required this.options,
    required this.child,
    this.isFaint = false,
    this.onRotate,
    super.key,
  });

  /// "writing", "text box" or "picture", for the handles' tooltips.
  final String name;
  final double scale;
  final bool isSelected;

  /// Handles that are always there, drawn faintly so they don't distract.
  final bool isFaint;
  final void Function(double dx, double dy) onMove;

  /// Called with how far the resize handle moved, in page units.
  final ValueChanged<Offset> onResize;

  /// Called with where the rotate handle is on the screen, or null for a box
  /// that doesn't turn.
  final ValueChanged<Offset>? onRotate;
  final List<_Option> options;
  final Widget child;

  /// Handles stay the same size on the screen, whatever the page's scale.
  double get _size => 32 / scale;

  /// How far the frame reaches beyond its box: half a handle.
  static double marginAt(double scale) => 16 / scale;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final showOutline = isSelected && !isFaint;
    return Stack(
      clipBehavior: Clip.none,
      // A picture fills its box exactly; the writing keeps its width and grows
      // with its text.
      fit: StackFit.passthrough,
      children: [
        Padding(
          padding: EdgeInsets.all(marginAt(scale)),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: showOutline
                  ? Border.all(color: colors.primary, width: 2 / scale)
                  : null,
            ),
            child: child,
          ),
        ),
        if (isSelected) ...[
          Positioned(
            left: 0,
            top: 0,
            child: _Handle(
              size: _size,
              icon: Icons.open_with,
              tooltip: 'Move $name',
              isFaint: isFaint,
              onDrag: (drag) =>
                  onMove(drag.delta.dx / scale, drag.delta.dy / scale),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: _OptionsHandle(
              size: _size,
              tooltip: '${name[0].toUpperCase()}${name.substring(1)} options',
              isFaint: isFaint,
              options: options,
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: _Handle(
              size: _size,
              icon: Icons.open_in_full,
              tooltip: 'Resize $name',
              isFaint: isFaint,
              onDrag: (drag) => onResize(drag.delta / scale),
            ),
          ),
          if (onRotate case final onRotate?)
            Positioned(
              left: 0,
              bottom: 0,
              child: _Handle(
                size: _size,
                icon: Icons.rotate_right,
                tooltip: 'Turn $name',
                isFaint: isFaint,
                onDrag: (drag) => onRotate(drag.globalPosition),
              ),
            ),
        ],
      ],
    );
  }
}

/// A round handle that starts dragging at once when touched, so that the
/// page doesn't scroll instead.
class _Handle extends StatelessWidget {
  const _Handle({
    required this.size,
    required this.icon,
    required this.tooltip,
    required this.isFaint,
    required this.onDrag,
  });

  final double size;
  final IconData icon;
  final String tooltip;
  final bool isFaint;
  final ValueChanged<DragUpdateDetails> onDrag;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: MouseRegion(
      cursor: SystemMouseCursors.move,
      child: RawGestureDetector(
        gestures: {
          ImmediateMultiDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                ImmediateMultiDragGestureRecognizer
              >(
                ImmediateMultiDragGestureRecognizer.new,
                (recognizer) => recognizer.onStart = (_) => _HandleDrag(onDrag),
              ),
        },
        child: _HandleLook(size: size, icon: icon, isFaint: isFaint),
      ),
    ),
  );
}

class _HandleDrag extends Drag {
  _HandleDrag(this.onDrag);

  final ValueChanged<DragUpdateDetails> onDrag;

  @override
  void update(DragUpdateDetails details) => onDrag(details);
}

class _OptionsHandle extends StatelessWidget {
  const _OptionsHandle({
    required this.size,
    required this.tooltip,
    required this.isFaint,
    required this.options,
  });

  final double size;
  final String tooltip;
  final bool isFaint;
  final List<_Option> options;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: tooltip,
    padding: EdgeInsets.zero,
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      for (final (label, icon, action) in options)
        PopupMenuItem(
          value: action,
          child: Row(
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: 12),
              Flexible(child: Text(label)),
            ],
          ),
        ),
    ],
    child: _HandleLook(size: size, icon: Icons.more_horiz, isFaint: isFaint),
  );
}

class _HandleLook extends StatelessWidget {
  const _HandleLook({
    required this.size,
    required this.icon,
    required this.isFaint,
  });

  final double size;
  final IconData icon;
  final bool isFaint;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Opacity(
      opacity: isFaint ? 0.55 : 1,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: colors.primary,
          shape: BoxShape.circle,
          border: Border.all(color: colors.onPrimary, width: size / 16),
        ),
        child: Icon(icon, size: size * 0.55, color: colors.onPrimary),
      ),
    );
  }
}

/// Asks for a text box's name. Returns the new name, empty to remove it, or
/// null to leave it as it is.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.name});

  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.name.isEmpty ? 'Name the box' : 'Rename the box'),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: 60,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(
        labelText: 'Name',
        hintText: 'For example: Python lists',
      ),
      onSubmitted: (name) => Navigator.pop(context, name),
    ),
    actions: [
      if (widget.name.isNotEmpty)
        TextButton(
          onPressed: () => Navigator.pop(context, ''),
          child: const Text('Remove name'),
        ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _name.text),
        child: const Text('Save'),
      ),
    ],
  );
}

/// Chooses a box's colour from a few soft ones, or the look's own
/// (PN-EDT-023).
class _ColourDialog extends StatelessWidget {
  const _ColourDialog({required this.style});

  final BoxStyle style;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // The bright shade, so the colours are easy to tell apart even in dark
    // mode, where boxes take a deeper shade of the same colour.
    Color shown(BoxColour colour) => boxColour(colour, Brightness.light);

    Widget swatch(String name, BoxColour? colour, Color? fill) {
      final isCurrent = style.colour == colour;
      return Tooltip(
        message: name,
        child: InkResponse(
          onTap: () => Navigator.pop(context, (colour: colour)),
          radius: 28,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: fill,
              shape: BoxShape.circle,
              border: Border.all(
                color: isCurrent
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                width: isCurrent ? 3 : 1,
              ),
            ),
            child: isCurrent
                ? Icon(
                    Icons.check,
                    color: fill == null
                        ? theme.colorScheme.onSurface
                        : Colors.black87,
                  )
                : colour == null
                ? Icon(
                    Icons.format_color_reset,
                    color: theme.colorScheme.onSurfaceVariant,
                  )
                : null,
          ),
        ),
      );
    }

    return AlertDialog(
      title: const Text('Colour'),
      content: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          swatch('No colour', null, null),
          for (final (colour, name) in boxColours)
            swatch(name, colour, shown(colour)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// Chooses the language of a code box, which colours its words
/// (PN-EDT-024).
class _LanguageDialog extends StatelessWidget {
  const _LanguageDialog({required this.current});

  final CodeLanguage? current;

  @override
  Widget build(BuildContext context) {
    Widget option(String name, CodeLanguage? language) => SimpleDialogOption(
      onPressed: () => Navigator.pop(context, (language: language)),
      child: Row(
        children: [
          SizedBox(
            width: 32,
            child: current == language ? const Icon(Icons.check) : null,
          ),
          Text(name),
        ],
      ),
    );

    return SimpleDialog(
      title: const Text('Language'),
      children: [
        option('None (no colours)', null),
        for (final language in CodeLanguage.values)
          option(language.title, language),
      ],
    );
  }
}

/// Tells [onChanged] how tall [child] is, after each frame in which its
/// height changed, in page units.
class _HeightWatcher extends SingleChildRenderObjectWidget {
  const _HeightWatcher({required this.onChanged, required super.child});

  final ValueChanged<double> onChanged;

  @override
  _RenderHeightWatcher createRenderObject(BuildContext context) =>
      _RenderHeightWatcher(onChanged);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderHeightWatcher renderObject,
  ) => renderObject.onChanged = onChanged;
}

class _RenderHeightWatcher extends RenderProxyBox {
  _RenderHeightWatcher(this.onChanged);

  ValueChanged<double> onChanged;
  double? _height;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (height == _height) return;
    _height = height;
    // The page can't change while it is being laid out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached) onChanged(height);
    });
  }
}
