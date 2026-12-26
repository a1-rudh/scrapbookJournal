import 'dart:typed_data';

import 'package:notebook_core/notebook_core.dart';

/// Keeps page layouts and pictures in memory only.
final class InMemoryPageRepository implements PageRepository {
  final _layouts = <EntityId, PageLayout>{};
  final _pictures = <EntityId, Uint8List>{};

  @override
  Future<PageLayout> layoutOf(EntityId entryId) async =>
      _layouts[entryId] ?? PageLayout.plain;

  @override
  Future<void> saveLayout(EntityId entryId, PageLayout layout) async =>
      _layouts[entryId] = layout;

  @override
  Future<Picture> addPicture(
    Uint8List bytes, {
    required String mediaType,
    required int width,
    required int height,
  }) async {
    if (bytes.length > PageRepository.maxPictureBytes) {
      throw ArgumentError.value(bytes.length, 'bytes', 'Too big');
    }
    final picture = Picture(
      id: EntityId.generate(),
      mediaType: mediaType,
      width: width,
      height: height,
    );
    _pictures[picture.id] = Uint8List.fromList(bytes);
    return picture;
  }

  @override
  Future<Uint8List?> pictureBytes(EntityId id) async => _pictures[id];
}
