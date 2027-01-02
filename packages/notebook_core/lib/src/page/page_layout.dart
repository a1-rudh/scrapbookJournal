import 'dart:math';

import '../identity/entity_id.dart';
import 'drawing.dart';
import 'picture.dart';
import 'placement.dart';
import 'text_box.dart';
import 'text_format.dart';

/// How an entry's page is laid out.
///
/// An entry starts as plain writing. Adding a picture or a text box turns it
/// into a scrapbook page: the writing becomes a box, and every box can be
/// moved, resized and stacked (ADR-0005, owner's choices of 2026-12-13 and
/// 2026-12-27). The page is [Placement.pageWidth] wide and grows downwards.
///
/// Like an entry, a layout never changes in place: each method returns a new
/// one.
final class PageLayout {
  const PageLayout({
    this.writing,
    this.writingStyle = const BoxStyle(),
    this.writingFormat = TextFormat.none,
    this.boxes = const [],
    this.pictures = const [],
    this.drawings = const [],
    this.order = const [],
  });

  /// Plain writing, with no boxes.
  static const plain = PageLayout();

  /// Where the entry's own writing is, or null on a plain page.
  final Placement? writing;

  /// How the entry's own writing looks.
  final BoxStyle writingStyle;

  /// The formatting of the entry's own writing, also on a plain page. The
  /// text itself belongs to the entry.
  final TextFormat writingFormat;

  /// Other boxes of writing, in the order they were added.
  final List<TextBox> boxes;

  /// The pictures, in the order they were added. [Placement.z] says which is
  /// in front.
  final List<PicturePiece> pictures;

  /// The boxes to draw in, in the order they were added.
  final List<DrawingBox> drawings;

  /// The ids of the boxes and pictures, in the order they were added to the
  /// page. A phone reads the page in this order (PN-EDT-019, owner's choice
  /// of 2026-12-27). One taken off the page keeps its place here, so that
  /// Undo puts it back where it was.
  final List<EntityId> order;

  /// The page in reading order: null for the entry's own writing, which comes
  /// first, then the ids of the boxes and pictures in the order they were
  /// added. Any not in [order] come last.
  List<EntityId?> get readingOrder {
    final present = {
      for (final box in boxes) box.id,
      for (final piece in pictures) piece.id,
      for (final drawing in drawings) drawing.id,
    };
    final listed = [
      for (final id in order)
        if (present.remove(id)) id,
    ];
    return [null, ...listed, ...present];
  }

  bool get isScrapbook => writing != null;

  /// The writing box a plain page gets when it becomes a scrapbook page.
  static const _firstWriting = Placement(
    x: 40,
    y: 24,
    width: Placement.pageWidth - 80,
    height: 0,
  );

  /// How far down a plain page's writing starts once it becomes a box, so
  /// that its bottom is this plus its height.
  static double get firstWritingTop => _firstWriting.y;

  /// How wide a new picture is, unless it is smaller than that.
  static const newPictureWidth = 360.0;

  /// How tall a new drawing box is. It is as wide as the first writing.
  static const newDrawingHeight = 320.0;

  /// How wide a text box added by double-tapping is.
  static const newBoxWidth = 320.0;
  // Wide enough that the handles of two boxes, one above the other, don't
  // touch.
  static const _gap = 48.0;

  PageLayout _copy({
    Placement? writing,
    BoxStyle? writingStyle,
    TextFormat? writingFormat,
    List<TextBox>? boxes,
    List<PicturePiece>? pictures,
    List<DrawingBox>? drawings,
    List<EntityId>? order,
  }) => PageLayout(
    writing: writing ?? this.writing ?? _firstWriting,
    writingStyle: writingStyle ?? this.writingStyle,
    writingFormat: writingFormat ?? this.writingFormat,
    boxes: boxes ?? this.boxes,
    pictures: pictures ?? this.pictures,
    drawings: drawings ?? this.drawings,
    order: order ?? this.order,
  );

  /// [order] with [id] at the end.
  List<EntityId> _withLast(EntityId id) => [
    for (final old in order)
      if (old != id) old,
    id,
  ];

  /// Adds [picture] below everything else, in front, and makes this a
  /// scrapbook page if it wasn't one.
  ///
  /// Writing grows with its text, so its height isn't stored. Pass how far down
  /// the lowest writing reaches now, in page units, as [textBottom].
  PageLayout withPicture(
    Picture picture, {
    required double textBottom,
    EntityId? pieceId,
  }) {
    final width = picture.width
        .toDouble()
        .clamp(Placement.minSize, newPictureWidth)
        .toDouble();
    final piece = PicturePiece(
      id: pieceId ?? EntityId.generate(),
      pictureId: picture.id,
      aspectRatio: picture.aspectRatio,
      placement: Placement(
        x: (Placement.pageWidth - width) / 2,
        y: _below(textBottom),
        width: width,
        height: width / picture.aspectRatio,
        z: _topZ + 1,
      ),
    );
    return _copy(pictures: [...pictures, piece], order: _withLast(piece.id));
  }

  /// Adds an empty text box, in front, and makes this a scrapbook page if it
  /// wasn't one.
  ///
  /// With [at], the box's top left is there. Otherwise it goes below
  /// everything else, as wide as the first writing box; [textBottom] is as
  /// for [withPicture].
  PageLayout withTextBox({
    required double textBottom,
    ({double x, double y})? at,
    EntityId? boxId,
  }) {
    final width = at == null ? _firstWriting.width : newBoxWidth;
    final box = TextBox(
      id: boxId ?? EntityId.generate(),
      placement: Placement(
        x: (at?.x ?? _firstWriting.x)
            .clamp(0, Placement.pageWidth - width)
            .toDouble(),
        y: at == null
            ? _below(textBottom)
            : at.y.clamp(0, double.infinity).toDouble(),
        width: width,
        height: 0,
        z: _topZ + 1,
      ),
    );
    return _copy(boxes: [...boxes, box], order: _withLast(box.id));
  }

  /// Adds an empty drawing box below everything else, in front, as wide as
  /// the first writing, and makes this a scrapbook page if it wasn't one.
  /// [textBottom] is as for [withPicture].
  PageLayout withDrawingBox({required double textBottom, EntityId? boxId}) {
    final drawing = DrawingBox(
      id: boxId ?? EntityId.generate(),
      placement: Placement(
        x: _firstWriting.x,
        y: _below(textBottom),
        width: _firstWriting.width,
        height: newDrawingHeight,
        z: _topZ + 1,
      ),
    );
    return _copy(
      drawings: [...drawings, drawing],
      order: _withLast(drawing.id),
    );
  }

  /// Where something added below everything else goes.
  double _below(double textBottom) {
    final bottoms = [
      textBottom,
      for (final piece in pictures) piece.placement.bottom,
      for (final drawing in drawings) drawing.placement.bottom,
    ];
    return bottoms.reduce((a, b) => a > b ? a : b) + _gap;
  }

  /// Makes room for a box that has just grown taller, so that it never
  /// covers what lay below it (owner's report of 2026-12-27).
  ///
  /// The box spans [left] to [right] and starts at [top], and its bottom
  /// moved from [oldBottom] to [newBottom]. Whatever starts in the bottom
  /// quarter of the box or below it, and overlaps it from side to side, moves
  /// down, and so does whatever lies below a thing that moved, so the page
  /// keeps its order. They move only as far as needed to keep the gap there
  /// was, up to the usual gap, so typing and deleting a line doesn't send
  /// them further and further down; something the box already overlapped
  /// gets the usual gap. Things placed over the upper part of the box stay
  /// where they are.
  PageLayout makeRoomBelow({
    required double left,
    required double right,
    required double top,
    required double oldBottom,
    required double newBottom,
  }) {
    if (newBottom <= oldBottom) return this;
    final items = <(EntityId?, Placement)>[
      if (writing case final writing?) (null, writing),
      for (final box in boxes) (box.id, box.placement),
      for (final piece in pictures) (piece.id, piece.placement),
      for (final drawing in drawings) (drawing.id, drawing.placement),
    ]..sort((a, b) => a.$2.y.compareTo(b.$2.y));
    bool overlaps(Placement placement, (double, double) span) =>
        placement.x < span.$2 && placement.x + placement.width > span.$1;
    final from = top + (oldBottom - top) * 0.75;
    bool isBelow(Placement placement) => placement.y >= from - 0.5;

    final first = items
        .where((item) => isBelow(item.$2) && overlaps(item.$2, (left, right)))
        .firstOrNull;
    if (first == null) return this;
    final firstTop = first.$2.y;
    final gap = firstTop >= oldBottom ? min(firstTop - oldBottom, _gap) : _gap;
    final by = newBottom + gap - firstTop;
    if (by <= 0) return this;

    final spans = [(left, right)];
    final moved = <EntityId?>{};
    for (final (id, placement) in items) {
      if (isBelow(placement) &&
          spans.any((span) => overlaps(placement, span))) {
        spans.add((placement.x, placement.x + placement.width));
        moved.add(id);
      }
    }
    Placement down(Placement placement) => placement.moveBy(0, by);
    return _copy(
      writing: moved.contains(null) ? down(writing!) : writing,
      boxes: [
        for (final box in boxes)
          moved.contains(box.id) ? box.place(down(box.placement)) : box,
      ],
      pictures: [
        for (final piece in pictures)
          moved.contains(piece.id) ? piece.place(down(piece.placement)) : piece,
      ],
      drawings: [
        for (final drawing in drawings)
          moved.contains(drawing.id)
              ? drawing.place(down(drawing.placement))
              : drawing,
      ],
    );
  }

  /// The same page, with a new id for everything on it (PN-DAT-027). The
  /// pictures themselves aren't copied: both pages show the same ones
  /// (PN-DAT-022).
  PageLayout copy() {
    final ids = {
      for (final id in readingOrder.nonNulls) id: EntityId.generate(),
    };
    return PageLayout(
      writing: writing,
      writingStyle: writingStyle,
      writingFormat: writingFormat,
      boxes: [
        for (final box in boxes)
          TextBox(
            id: ids[box.id]!,
            placement: box.placement,
            text: box.text,
            format: box.format,
            style: box.style,
          ),
      ],
      pictures: [
        for (final piece in pictures)
          PicturePiece(
            id: ids[piece.id]!,
            pictureId: piece.pictureId,
            aspectRatio: piece.aspectRatio,
            placement: piece.placement,
          ),
      ],
      drawings: [
        for (final drawing in drawings)
          DrawingBox(
            id: ids[drawing.id]!,
            placement: drawing.placement,
            strokes: drawing.strokes,
            labels: [
              for (final label in drawing.labels)
                DrawingLabel(
                  id: EntityId.generate(),
                  x: label.x,
                  y: label.y,
                  text: label.text,
                ),
            ],
          ),
      ],
      order: ids.values.toList(),
    );
  }

  /// The page with nothing written, drawn or shown on it: boxes keep their
  /// looks, names and widths, and a picture becomes a spot that waits for one.
  ///
  /// Empty boxes are shorter, so what was below long writing moves up.
  PageLayout emptied() {
    final writing = this.writing;
    if (writing == null) return this;
    Placement shorter(Placement old, BoxLook look, int lines) =>
        old.withHeight(min(old.height, look.heightFor(lines)));
    final small = <EntityId?, Placement>{
      null: shorter(writing, writingStyle.look, 4),
      for (final box in boxes)
        box.id: shorter(box.placement, box.style.look, 2),
      for (final piece in pictures) piece.id: piece.placement,
      for (final drawing in drawings) drawing.id: drawing.placement,
    };
    final up = _closeGaps(small);
    Placement place(EntityId? id) => small[id]!.moveBy(0, -up[id]!);
    return _copy(
      writing: place(null),
      writingFormat: TextFormat.none,
      boxes: [
        for (final box in boxes)
          TextBox(id: box.id, placement: place(box.id), style: box.style),
      ],
      pictures: [
        for (final piece in pictures)
          PicturePiece.spot(id: piece.id, placement: place(piece.id)),
      ],
      drawings: [
        for (final drawing in drawings)
          DrawingBox(id: drawing.id, placement: place(drawing.id)),
      ],
    );
  }

  /// How far up everything can go now that it has become as short as in
  /// [small].
  ///
  /// The page is cut into bands wherever nothing crosses from side to side.
  /// Things in a band stay as they were to each other, and so do the gaps
  /// between bands, so nothing can end up on top of something else.
  Map<EntityId?, double> _closeGaps(Map<EntityId?, Placement> small) {
    final old = <(EntityId?, Placement)>[
      (null, writing!),
      for (final box in boxes) (box.id, box.placement),
      for (final piece in pictures) (piece.id, piece.placement),
      for (final drawing in drawings) (drawing.id, drawing.placement),
    ]..sort((a, b) => a.$2.y.compareTo(b.$2.y));
    final up = <EntityId?, double>{};
    var closed = 0.0;
    var oldBottom = double.negativeInfinity;
    var newBottom = double.negativeInfinity;
    for (final (id, placement) in old) {
      if (placement.y >= oldBottom && up.isNotEmpty) {
        // A new band. What the last one lost, everything from here on gains.
        closed += oldBottom - newBottom;
        newBottom = double.negativeInfinity;
      }
      up[id] = closed;
      oldBottom = max(oldBottom, placement.bottom);
      newBottom = max(newBottom, small[id]!.bottom);
    }
    return up;
  }

  /// Remembers how tall the box with [id] is, or the writing if it is null.
  PageLayout withHeight(EntityId? id, double height) {
    if (id == null) return placeWriting(writing!.withHeight(height));
    return _copy(
      boxes: [
        for (final box in boxes)
          box.id == id ? box.place(box.placement.withHeight(height)) : box,
      ],
    );
  }

  /// Moves or resizes the writing box.
  PageLayout placeWriting(Placement placement) => _copy(writing: placement);

  /// Changes how the entry's own writing looks.
  PageLayout styleWriting(BoxStyle style) => _copy(writingStyle: style);

  /// Changes the formatting of the entry's own writing. A plain page stays
  /// plain.
  PageLayout formatWriting(TextFormat format) => PageLayout(
    writing: writing,
    writingStyle: writingStyle,
    writingFormat: format,
    boxes: boxes,
    pictures: pictures,
    drawings: drawings,
    order: order,
  );

  /// Replaces the box with the same id as [box].
  PageLayout updateBox(TextBox box) =>
      _copy(boxes: [for (final old in boxes) old.id == box.id ? box : old]);

  /// Takes the box with [boxId] off the page.
  PageLayout removeBox(EntityId boxId) => _copy(
    boxes: [
      for (final box in boxes)
        if (box.id != boxId) box,
    ],
  );

  /// Puts back a box taken off with [removeBox].
  PageLayout restoreBox(TextBox box) =>
      _copy(boxes: [...removeBox(box.id).boxes, box]);

  /// Replaces the piece with the same id as [piece].
  PageLayout updatePiece(PicturePiece piece) => _copy(
    pictures: [for (final old in pictures) old.id == piece.id ? piece : old],
  );

  /// Takes the piece with [pieceId] off the page. Its picture is kept, so
  /// that [restorePiece] can put it back (PN-DAT-023, PN-DAT-024).
  PageLayout removePiece(EntityId pieceId) => _copy(
    pictures: [
      for (final piece in pictures)
        if (piece.id != pieceId) piece,
    ],
  );

  /// Puts back a piece taken off with [removePiece].
  PageLayout restorePiece(PicturePiece piece) =>
      _copy(pictures: [...removePiece(piece.id).pictures, piece]);

  /// Replaces the drawing box with the same id as [drawing].
  PageLayout updateDrawing(DrawingBox drawing) => _copy(
    drawings: [
      for (final old in drawings) old.id == drawing.id ? drawing : old,
    ],
  );

  /// Takes the drawing box with [drawingId] off the page.
  PageLayout removeDrawing(EntityId drawingId) => _copy(
    drawings: [
      for (final drawing in drawings)
        if (drawing.id != drawingId) drawing,
    ],
  );

  /// Puts back a drawing box taken off with [removeDrawing].
  PageLayout restoreDrawing(DrawingBox drawing) =>
      _copy(drawings: [...removeDrawing(drawing.id).drawings, drawing]);

  /// Puts the box or piece with [id], or the writing if it is null, in front
  /// of everything else (PN-EDT-009).
  PageLayout bringToFront(EntityId? id) => _setZ(id, _topZ + 1);

  /// Puts the box or piece with [id], or the writing if it is null, behind
  /// everything else.
  PageLayout sendToBack(EntityId? id) => _setZ(id, _bottomZ - 1);

  PageLayout _setZ(EntityId? id, int z) {
    final writing = this.writing;
    if (writing == null) return this;
    if (id == null) return placeWriting(writing.withZ(z));
    for (final box in boxes) {
      if (box.id == id) return updateBox(box.place(box.placement.withZ(z)));
    }
    for (final piece in pictures) {
      if (piece.id == id) {
        return updatePiece(piece.place(piece.placement.withZ(z)));
      }
    }
    for (final drawing in drawings) {
      if (drawing.id == id) {
        return updateDrawing(drawing.place(drawing.placement.withZ(z)));
      }
    }
    return this;
  }

  Iterable<int> get _zs => [
    ?writing?.z,
    for (final box in boxes) box.placement.z,
    for (final piece in pictures) piece.placement.z,
    for (final drawing in drawings) drawing.placement.z,
  ];

  int get _topZ => _zs.fold(0, (a, b) => a > b ? a : b);

  int get _bottomZ => _zs.fold(0, (a, b) => a < b ? a : b);

  @override
  bool operator ==(Object other) =>
      other is PageLayout &&
      other.writing == writing &&
      other.writingStyle == writingStyle &&
      other.writingFormat == writingFormat &&
      _same(other.boxes, boxes) &&
      _same(other.pictures, pictures) &&
      _same(other.drawings, drawings) &&
      _same(other.order, order);

  static bool _same(List<Object> a, List<Object> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    writing,
    writingStyle,
    writingFormat,
    Object.hashAll(boxes),
    Object.hashAll(pictures),
    Object.hashAll(drawings),
    Object.hashAll(order),
  );
}
