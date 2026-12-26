import '../identity/entity_id.dart';
import 'placement.dart';

/// A picture the user added, kept exactly as it was imported (PN-DAT-020).
///
/// It has its own [id] (PN-DAT-019), so one picture can be on several pages
/// (PN-DAT-022). Its bytes are fetched separately, only when it is shown.
final class Picture {
  const Picture({
    required this.id,
    required this.mediaType,
    required this.width,
    required this.height,
  });

  final EntityId id;

  /// Such as `image/jpeg`.
  final String mediaType;

  /// In pixels, as it is shown.
  final int width;
  final int height;

  /// Width over height.
  double get aspectRatio => width / height;
}

/// One picture on a page: a box that can be moved, resized and stacked.
final class PicturePiece {
  const PicturePiece({
    required this.id,
    required this.pictureId,
    required this.aspectRatio,
    required this.placement,
  });

  /// The piece's own id. The same picture on another page is another piece
  /// with another id (PN-DAT-025, PN-DAT-027).
  final EntityId id;
  final EntityId pictureId;

  /// Width over height, so that resizing keeps the picture's shape.
  final double aspectRatio;
  final Placement placement;

  PicturePiece place(Placement newPlacement) => PicturePiece(
    id: id,
    pictureId: pictureId,
    aspectRatio: aspectRatio,
    placement: newPlacement,
  );

  @override
  bool operator ==(Object other) =>
      other is PicturePiece &&
      other.id == id &&
      other.pictureId == pictureId &&
      other.aspectRatio == aspectRatio &&
      other.placement == placement;

  @override
  int get hashCode => Object.hash(id, pictureId, aspectRatio, placement);
}
