import 'dart:math';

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

/// One picture on a page: a box that can be moved, resized and stacked. On a
/// page from a template it can also be a spot that waits for a picture.
final class PicturePiece {
  const PicturePiece({
    required this.id,
    required this.pictureId,
    required this.aspectRatio,
    required this.placement,
  });

  /// A place for a picture that isn't chosen yet.
  PicturePiece.spot({required this.id, required this.placement})
    : pictureId = null,
      aspectRatio = placement.width / placement.height;

  /// The piece's own id. The same picture on another page is another piece
  /// with another id (PN-DAT-025, PN-DAT-027).
  final EntityId id;

  /// Null for a spot that waits for a picture.
  final EntityId? pictureId;

  bool get isSpot => pictureId == null;

  /// Width over height, so that resizing keeps the picture's shape.
  final double aspectRatio;
  final Placement placement;

  PicturePiece place(Placement newPlacement) => PicturePiece(
    id: id,
    pictureId: pictureId,
    aspectRatio: aspectRatio,
    placement: newPlacement,
  );

  /// Puts [picture] in this spot, as large as fits, in its middle.
  PicturePiece fill(Picture picture) {
    final spot = placement;
    var width = spot.width;
    if (width / picture.aspectRatio > spot.height) {
      width = max(Placement.minSize, spot.height * picture.aspectRatio);
    }
    final height = width / picture.aspectRatio;
    return PicturePiece(
      id: id,
      pictureId: picture.id,
      aspectRatio: picture.aspectRatio,
      placement: Placement(
        x: spot.x + (spot.width - width) / 2,
        y: spot.y + max(0, (spot.height - height) / 2),
        width: width,
        height: height,
        rotation: spot.rotation,
        z: spot.z,
      ),
    );
  }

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
