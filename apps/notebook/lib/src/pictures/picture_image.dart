import 'dart:math';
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
  const PictureImage(this.pages, this.id, {this.fill});

  final PageRepository pages;
  final EntityId id;

  /// Decodes the picture just large enough to cover this many pixels, for a
  /// cover. Null leaves the size to [ResizeImage].
  final ({int width, int height})? fill;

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
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await decode(
      buffer,
      getTargetSize: switch (fill) {
        null => null,
        final fill => (width, height) {
          final scale = max(fill.width / width, fill.height / height);
          // Never larger than it is. The height follows from the width.
          return scale >= 1
              ? const ui.TargetImageSize()
              : ui.TargetImageSize(width: max(1, (width * scale).ceil()));
        },
      },
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return ImageInfo(image: frame.image);
  }

  @override
  bool operator ==(Object other) =>
      other is PictureImage &&
      identical(other.pages, pages) &&
      other.id == id &&
      other.fill == fill;

  @override
  int get hashCode => Object.hash(identityHashCode(pages), id, fill);
}
