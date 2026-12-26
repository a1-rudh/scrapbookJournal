import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:notebook_core/notebook_core.dart';

/// A picture from the notes, for `Image`.
///
/// Its bytes are read only when it is shown, and dropped once it is decoded.
/// Wrap it in [ResizeImage] so that only a screen-sized copy is kept in memory
/// (PN-PER-006, PN-PER-007).
@immutable
class PictureImage extends ImageProvider<PictureImage> {
  const PictureImage(this.pages, this.id);

  final PageRepository pages;
  final EntityId id;

  @override
  Future<PictureImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    PictureImage key,
    ImageDecoderCallback decode,
  ) => OneFrameImageStreamCompleter(_load(decode));

  Future<ImageInfo> _load(ImageDecoderCallback decode) async {
    final bytes = await pages.pictureBytes(id);
    if (bytes == null) throw StateError('The picture is missing.');
    final codec = await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    final frame = await codec.getNextFrame();
    codec.dispose();
    return ImageInfo(image: frame.image);
  }

  @override
  bool operator ==(Object other) =>
      other is PictureImage && identical(other.pages, pages) && other.id == id;

  @override
  int get hashCode => Object.hash(identityHashCode(pages), id);
}
