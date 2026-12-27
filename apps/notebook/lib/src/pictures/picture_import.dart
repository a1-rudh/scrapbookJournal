import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:notebook_core/notebook_core.dart';

import 'picture_files.dart';

/// The chosen file isn't a picture this device can show.
final class NotAPicture implements Exception {
  const NotAPicture();
}

/// What to tell the owner when a picture can't be used.
String pictureProblem(Exception error) => switch (error) {
  PictureTooBig() => "That picture is larger than 50 MB, so it can't be added",
  NotAPicture() => "That file isn't a picture MindScribe can show",
  _ => "The picture couldn't be added",
};

/// Checks that [chosen] is a picture and keeps it, exactly as it is
/// (PN-DAT-020).
///
/// Throws [NotAPicture] if it can't be shown, and [PictureTooBig] if it is
/// too large.
Future<Picture> keepPicture(PageRepository pages, ChosenPicture chosen) async {
  final bytes = chosen.bytes;
  if (bytes.length > PageRepository.maxPictureBytes) {
    throw const PictureTooBig();
  }
  final (width, height) = await pictureSize(bytes);
  return pages.addPicture(
    bytes,
    mediaType: chosen.mediaType ?? mediaTypeOf(bytes),
    width: width,
    height: height,
  );
}

/// The width and height of the picture in [bytes], as it is shown: a photo
/// taken with the phone on its side is turned the right way first.
///
/// It is decoded by Flutter's own decoders, away from the screen's thread
/// (threat model, A8).
Future<(int, int)> pictureSize(Uint8List bytes) async {
  final ui.Codec codec;
  try {
    codec = await ui.instantiateImageCodecFromBuffer(
      await ui.ImmutableBuffer.fromUint8List(bytes),
    );
  } on Exception {
    throw const NotAPicture();
  }
  try {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    try {
      if (image.width == 0 || image.height == 0) throw const NotAPicture();
      return (image.width, image.height);
    } finally {
      image.dispose();
    }
  } on NotAPicture {
    rethrow;
  } on Exception {
    throw const NotAPicture();
  } finally {
    codec.dispose();
  }
}

/// The kind of picture in [bytes], from its first few bytes.
String mediaTypeOf(Uint8List bytes) {
  bool startsWith(List<int> start, [int at = 0]) {
    if (bytes.length < at + start.length) return false;
    for (var i = 0; i < start.length; i++) {
      if (bytes[at + i] != start[i]) return false;
    }
    return true;
  }

  if (startsWith([0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (startsWith([0x89, 0x50, 0x4E, 0x47])) return 'image/png';
  if (startsWith('GIF8'.codeUnits)) return 'image/gif';
  if (startsWith('RIFF'.codeUnits) && startsWith('WEBP'.codeUnits, 8)) {
    return 'image/webp';
  }
  if (startsWith('BM'.codeUnits)) return 'image/bmp';
  return 'application/octet-stream';
}
