import '../identity/entity_id.dart';
import 'picture.dart';
import 'placement.dart';

/// How an entry's page is laid out.
///
/// An entry starts as plain writing. Adding a picture turns it into a
/// scrapbook page: the writing becomes a box, and every box can be moved,
/// resized and stacked (ADR-0005, owner's choice of 2026-12-13). The page is
/// [Placement.pageWidth] wide and grows downwards (owner's choice of
/// 2026-12-27).
///
/// Like an entry, a layout never changes in place: each method returns a new
/// one.
final class PageLayout {
  const PageLayout({this.writing, this.pictures = const []});

  /// Plain writing, with no boxes.
  static const plain = PageLayout();

  /// Where the writing box is, or null on a plain page.
  final Placement? writing;

  /// The pictures, in no particular order. [Placement.z] says which is in
  /// front.
  final List<PicturePiece> pictures;

  bool get isScrapbook => writing != null;

  /// The writing box a plain page gets when it becomes a scrapbook page.
  static const _firstWriting = Placement(
    x: 40,
    y: 24,
    width: Placement.pageWidth - 80,
    height: 0,
  );

  /// How wide a new picture is, unless it is smaller than that.
  static const newPictureWidth = 360.0;
  static const _gap = 24.0;

  /// Adds [picture] below everything else, in front, and makes this a
  /// scrapbook page if it wasn't one.
  ///
  /// The writing box grows with its writing, so its height isn't stored. Pass
  /// how tall it is now as [writingHeight].
  PageLayout withPicture(
    Picture picture, {
    required double writingHeight,
    EntityId? pieceId,
  }) {
    final writing = this.writing ?? _firstWriting;
    final bottoms = [
      writing.y + writingHeight,
      for (final piece in pictures) piece.placement.bottom,
    ];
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
        y: bottoms.reduce((a, b) => a > b ? a : b) + _gap,
        width: width,
        height: width / picture.aspectRatio,
        z: _topZ(writing) + 1,
      ),
    );
    return PageLayout(writing: writing, pictures: [...pictures, piece]);
  }

  /// Moves or resizes the writing box.
  PageLayout placeWriting(Placement placement) =>
      PageLayout(writing: placement, pictures: pictures);

  /// Replaces the piece with the same id as [piece].
  PageLayout updatePiece(PicturePiece piece) => PageLayout(
    writing: writing,
    pictures: [for (final old in pictures) old.id == piece.id ? piece : old],
  );

  /// Takes the piece with [pieceId] off the page. Its picture is kept, so
  /// that [restorePiece] can put it back (PN-DAT-023, PN-DAT-024).
  PageLayout removePiece(EntityId pieceId) => PageLayout(
    writing: writing,
    pictures: [
      for (final piece in pictures)
        if (piece.id != pieceId) piece,
    ],
  );

  /// Puts back a piece taken off with [removePiece].
  PageLayout restorePiece(PicturePiece piece) => PageLayout(
    writing: writing,
    pictures: [...removePiece(piece.id).pictures, piece],
  );

  /// Puts the piece with [pieceId], or the writing if it is null, in front of
  /// everything else (PN-EDT-009).
  PageLayout bringToFront(EntityId? pieceId) =>
      _setZ(pieceId, (writing) => _topZ(writing) + 1);

  /// Puts the piece with [pieceId], or the writing if it is null, behind
  /// everything else.
  PageLayout sendToBack(EntityId? pieceId) =>
      _setZ(pieceId, (writing) => _bottomZ(writing) - 1);

  PageLayout _setZ(EntityId? pieceId, int Function(Placement writing) zFor) {
    final writing = this.writing;
    if (writing == null) return this;
    final z = zFor(writing);
    if (pieceId == null) return placeWriting(writing.withZ(z));
    final piece = pictures.where((piece) => piece.id == pieceId).firstOrNull;
    if (piece == null) return this;
    return updatePiece(piece.place(piece.placement.withZ(z)));
  }

  Iterable<int> _zs(Placement writing) => [
    writing.z,
    for (final piece in pictures) piece.placement.z,
  ];

  int _topZ(Placement writing) => _zs(writing).reduce((a, b) => a > b ? a : b);

  int _bottomZ(Placement writing) =>
      _zs(writing).reduce((a, b) => a < b ? a : b);

  @override
  bool operator ==(Object other) {
    if (other is! PageLayout || other.writing != writing) return false;
    if (other.pictures.length != pictures.length) return false;
    for (var i = 0; i < pictures.length; i++) {
      if (other.pictures[i] != pictures[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(writing, Object.hashAll(pictures));
}
