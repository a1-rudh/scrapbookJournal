import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../pictures/picture_image.dart';
import 'entry_draft.dart';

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
    super.key,
  });

  final EntryDraft draft;

  /// The writing box's contents.
  final Widget writing;

  /// How big the page is shown: 1 is actual size. Null fits it to the space.
  final double? scale;

  /// Called while pinching, with the new scale, or null for fitted.
  final ValueChanged<double?> onZoom;

  /// Called with true when a pinch starts and false when it ends, so that the
  /// page around can stop scrolling meanwhile.
  final ValueChanged<bool> onPinch;

  /// The most a page can be zoomed in.
  static const maxScale = 2.0;

  /// The picture whose handles show, or null.
  final EntityId? selected;
  final ValueChanged<EntityId?> onSelect;

  @override
  State<ScrapbookPage> createState() => _ScrapbookPageState();
}

class _ScrapbookPageState extends State<ScrapbookPage> {
  /// Room below the lowest box, to drag things further down.
  static const _roomBelow = 200.0;
  static const _minHeight = 480.0;

  final _pieceKeys = <EntityId, GlobalKey>{};
  final _sideways = ScrollController();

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
      final box = _pieceKeys[selected]?.currentContext;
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
    super.dispose();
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
    _touches.remove(event.pointer);
    if (_isPinching && _touches.length < 2) {
      setState(() => _pinchStartDistance = null);
      widget.onPinch(false);
    }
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
    final lowest = pictures
        .map((piece) => piece.placement.bottom)
        .fold(0.0, max);
    final boxes = <(int, Widget)>[
      (writing.z, _writingBox(writing, scale)),
      for (final piece in pictures)
        (piece.placement.z, _pictureBox(piece, scale)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    _pieceKeys.removeWhere((id, _) => !pictures.any((piece) => piece.id == id));
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () => widget.onSelect(null),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Makes the page tall enough for the lowest picture. The writing
          // box makes it tall enough for itself.
          SizedBox(
            width: Placement.pageWidth,
            height: max(_minHeight, lowest + _roomBelow),
          ),
          for (final (_, box) in boxes) box,
        ],
      ),
    );
  }

  Widget _writingBox(Placement writing, double scale) => Padding(
    padding: EdgeInsets.only(left: writing.x, top: writing.y, bottom: 48),
    child: Transform.translate(
      offset: Offset(-_BoxFrame.marginAt(scale), -_BoxFrame.marginAt(scale)),
      child: SizedBox(
        width: writing.width + 2 * _BoxFrame.marginAt(scale),
        child: _BoxFrame(
          name: 'writing',
          scale: scale,
          isSelected: true,
          isFaint: true,
          onMove: (dx, dy) => _draft.layout = _layout.placeWriting(
            _layout.writing!.moveBy(dx, dy),
          ),
          onResize: (dx) {
            final now = _layout.writing!;
            _draft.layout = _layout.placeWriting(now.resizeTo(now.width + dx));
          },
          options: [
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
          child: widget.writing,
        ),
      ),
    ),
  );

  Widget _pictureBox(PicturePiece piece, double scale) {
    final placement = piece.placement;
    final isSelected = widget.selected == piece.id;
    final key = _pieceKeys.putIfAbsent(piece.id, GlobalKey.new);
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

    return Positioned(
      key: ValueKey(piece.id),
      left: placement.x - margin,
      top: placement.y - margin,
      width: placement.width + 2 * margin,
      height: placement.height + 2 * margin,
      child: _BoxFrame(
        key: key,
        name: 'picture',
        scale: scale,
        isSelected: isSelected,
        onMove: move,
        onResize: (dx) {
          final now = current();
          _draft.layout = _layout.updatePiece(
            now.place(
              now.placement.resizeTo(
                now.placement.width + dx,
                aspectRatio: now.aspectRatio,
              ),
            ),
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
          ('Remove from page', Icons.delete_outline, () => _remove(piece)),
        ],
        // Any touch or click chooses the picture and shows its handles.
        child: GestureDetector(
          onTap: () => widget.onSelect(piece.id),
          child: GestureDetector(
            // A finger drags the page instead, so that it can scroll.
            supportedDevices: const {PointerDeviceKind.mouse},
            onPanStart: (_) => widget.onSelect(piece.id),
            onPanUpdate: (details) =>
                move(details.delta.dx / scale, details.delta.dy / scale),
            child: _Photo(
              pages: _draft.data.pages,
              piece: piece,
              pixelsWide: placement.width * scale,
            ),
          ),
        ),
      ),
    );
  }

  /// Takes the picture off the page, with Undo. The picture itself is kept
  /// (PN-DAT-023).
  void _remove(PicturePiece piece) {
    widget.onSelect(null);
    _draft.layout = _layout.removePiece(piece.id);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Picture removed from the page'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () {
              if (!_draft.isDisposed) {
                _draft.layout = _draft.layout.restorePiece(piece);
              }
            },
          ),
        ),
      );
  }
}

/// A picture, framed like a print, decoded only at the size it is shown.
class _Photo extends StatelessWidget {
  const _Photo({
    required this.pages,
    required this.piece,
    required this.pixelsWide,
  });

  final PageRepository pages;
  final PicturePiece piece;

  /// How wide it is on the screen, in logical pixels.
  final double pixelsWide;

  /// Decoding again at every step of a resize would be slow, so sizes are
  /// rounded up to steps of this many pixels.
  static const _step = 256;

  @override
  Widget build(BuildContext context) {
    final device = MediaQuery.devicePixelRatioOf(context);
    final wanted = (pixelsWide * device / _step).ceil() * _step;
    final colors = Theme.of(context).colorScheme;
    return Container(
      // A white edge, like a printed photo.
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Image(
        image: ResizeImage(
          PictureImage(pages, piece.pictureId),
          width: max(_step, wanted),
          policy: ResizeImagePolicy.fit,
        ),
        fit: BoxFit.fill,
        gaplessPlayback: true,
        semanticLabel: 'Picture',
        errorBuilder: (context, _, _) => ColoredBox(
          color: colors.surfaceContainerHighest,
          child: Center(
            child: Icon(
              Icons.broken_image_outlined,
              color: colors.onSurfaceVariant,
              semanticLabel: 'Picture missing',
            ),
          ),
        ),
      ),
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
    super.key,
  });

  /// "writing" or "picture", for the handles' tooltips.
  final String name;
  final double scale;
  final bool isSelected;

  /// Handles that are always there, drawn faintly so they don't distract.
  final bool isFaint;
  final void Function(double dx, double dy) onMove;
  final void Function(double dx) onResize;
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
              onDrag: (delta) => onMove(delta.dx / scale, delta.dy / scale),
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
              onDrag: (delta) => onResize(delta.dx / scale),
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
  final ValueChanged<Offset> onDrag;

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

  final ValueChanged<Offset> onDrag;

  @override
  void update(DragUpdateDetails details) => onDrag(details.delta);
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
