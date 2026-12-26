import 'dart:typed_data';

import '../identity/entity_id.dart';
import 'page_layout.dart';
import 'picture.dart';

/// Where page layouts and pictures are kept. See `NotebookRepository` for why
/// this is an interface.
abstract interface class PageRepository {
  /// The largest picture that can be added, in bytes. Bigger files are
  /// refused, so that a strange file can't fill the memory (threat model,
  /// A8).
  static const maxPictureBytes = 50 << 20;

  /// The layout of the entry with [entryId]. A plain page if it has none or
  /// doesn't exist yet.
  Future<PageLayout> layoutOf(EntityId entryId);

  /// Stores [layout] for the entry with [entryId], which must already be
  /// saved.
  Future<void> saveLayout(EntityId entryId, PageLayout layout);

  /// Keeps [bytes] as a new picture and returns it. [width] and [height] are
  /// its size in pixels.
  Future<Picture> addPicture(
    Uint8List bytes, {
    required String mediaType,
    required int width,
    required int height,
  });

  /// The bytes of the picture with [id], or null if there is no such picture.
  Future<Uint8List?> pictureBytes(EntityId id);
}
