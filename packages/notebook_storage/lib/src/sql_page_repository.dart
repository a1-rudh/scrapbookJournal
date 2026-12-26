import 'dart:convert';
import 'dart:typed_data';

import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'store.dart';

/// Keeps page layouts and pictures in the database (ADR-0005, ADR-0009).
///
/// A scrapbook page is a `canvas` surface. The writing stays the entry's text
/// block, now with a place; each picture is a `picture` block whose payload
/// names its picture.
final class SqlPageRepository extends Store implements PageRepository {
  SqlPageRepository(super.database);

  static const _pictureType = 'picture';
  static const _payloadVersion = 1;

  @override
  Future<PageLayout> layoutOf(EntityId entryId) async {
    final surface = read(
      'SELECT id, layout_mode FROM surfaces WHERE owner_id = ?',
      ['$entryId'],
    ).firstOrNull;
    if (surface == null || surface['layout_mode'] != 'canvas') {
      return PageLayout.plain;
    }
    final surfaceId = surface['id'];
    final text = read(
      "SELECT * FROM blocks WHERE surface_id = ? AND type = 'text'",
      [surfaceId],
    ).firstOrNull;
    return PageLayout(
      writing: text == null ? null : _placement(text),
      pictures: [
        for (final row in read(
          'SELECT b.*, a.width AS pixels_wide, a.height AS pixels_high '
          'FROM blocks b LEFT JOIN attachments a '
          "ON a.id = json_extract(b.payload, '\$.picture') "
          'WHERE b.surface_id = ? AND b.type = ? ORDER BY b.reading_order',
          [surfaceId, _pictureType],
        ))
          _piece(row),
      ],
    );
  }

  @override
  Future<void> saveLayout(EntityId entryId, PageLayout layout) async =>
      change(() {
        final surface = read('SELECT id FROM surfaces WHERE owner_id = ?', [
          '$entryId',
        ]).firstOrNull;
        if (surface == null) throw StateError('Save the entry first.');
        final surfaceId = surface['id'] as String;
        final writing = layout.writing;
        if (writing == null) return;

        if (write(
          "UPDATE surfaces SET layout_mode = 'canvas', width = ? "
          "WHERE id = ? AND (layout_mode, width) IS NOT ('canvas', ?)",
          [Placement.pageWidth, surfaceId, Placement.pageWidth],
        )) {
          noteChange(surfaceId);
        }
        final text = read(
          "SELECT id FROM blocks WHERE surface_id = ? AND type = 'text'",
          [surfaceId],
        ).firstOrNull;
        if (text != null && _place(text['id'] as String, writing)) {
          noteChange(text['id'] as String);
        }

        // Pictures taken off the page. Their pictures stay until nothing uses
        // them (PN-DAT-023). The page counts as changed, so that the removal
        // wins over an older copy in a backup.
        final kept = {for (final piece in layout.pictures) '${piece.id}'};
        final before = read(
          'SELECT id, reading_order FROM blocks '
          'WHERE surface_id = ? AND type = ?',
          [surfaceId, _pictureType],
        );
        for (final row in before) {
          final id = row['id'] as String;
          if (kept.contains(id)) continue;
          write('DELETE FROM blocks WHERE id = ?', [id]);
          write('DELETE FROM changes WHERE entity_id = ?', [id]);
          write('DELETE FROM entities WHERE id = ?', [id]);
          noteChange(surfaceId);
        }

        final existing = {for (final row in before) row['id'] as String};
        var last =
            read(
                  'SELECT max(reading_order) AS last FROM blocks '
                  'WHERE surface_id = ?',
                  [surfaceId],
                ).single['last']
                as String? ??
            'a';
        for (final piece in layout.pictures) {
          final id = '${piece.id}';
          if (!existing.contains(id)) {
            register(id, 'block');
            last = _after(last);
            write(
              'INSERT INTO blocks (id, surface_id, reading_order, type, '
              'payload_version, payload) VALUES (?, ?, ?, ?, ?, ?)',
              [
                id,
                surfaceId,
                last,
                _pictureType,
                _payloadVersion,
                jsonEncode({'picture': '${piece.pictureId}'}),
              ],
            );
          }
          if (_place(id, piece.placement) || !existing.contains(id)) {
            noteChange(id);
          }
        }
      });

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
    change(() {
      final id = '${picture.id}';
      register(id, 'attachment');
      write(
        'INSERT INTO attachments (id, media_type, width, height, added_at, '
        'bytes) VALUES (?, ?, ?, ?, ?, ?)',
        [id, mediaType, width, height, toMicros(DateTime.now()), bytes],
      );
      noteChange(id);
    });
    return picture;
  }

  @override
  Future<Uint8List?> pictureBytes(EntityId id) async =>
      read('SELECT bytes FROM attachments WHERE id = ?', [
            '$id',
          ]).firstOrNull?['bytes']
          as Uint8List?;

  /// True means the block's place changed.
  bool _place(String blockId, Placement placement) {
    final values = [
      placement.x,
      placement.y,
      placement.width,
      placement.height,
      placement.rotation,
      placement.z,
    ];
    return write(
      'UPDATE blocks SET x = ?, y = ?, width = ?, height = ?, rotation = ?, '
      'z = ? WHERE id = ? AND (x, y, width, height, rotation, z) IS NOT '
      '(?, ?, ?, ?, ?, ?)',
      [...values, blockId, ...values],
    );
  }

  static Placement _placement(Row row) => Placement(
    x: row['x'] as double? ?? 0,
    y: row['y'] as double? ?? 0,
    width: row['width'] as double? ?? Placement.pageWidth,
    height: row['height'] as double? ?? 0,
    rotation: row['rotation'] as double? ?? 0,
    z: row['z'] as int? ?? 0,
  );

  static PicturePiece _piece(Row row) {
    final payload =
        jsonDecode(row['payload'] as String) as Map<String, Object?>;
    final placement = _placement(row);
    final wide = row['pixels_wide'] as int?;
    final high = row['pixels_high'] as int?;
    return PicturePiece(
      id: toId(row['id'])!,
      pictureId: EntityId.parse(payload['picture']! as String),
      // A picture that is missing still keeps the shape of its box.
      aspectRatio: wide != null && high != null && high > 0
          ? wide / high
          : placement.width / placement.height,
      placement: placement,
    );
  }

  /// A reading order that sorts after [key]: "a", "b", ... "z", "zb", ...
  static String _after(String key) {
    final last = key.codeUnitAt(key.length - 1);
    if (last < 'z'.codeUnitAt(0)) {
      return key.substring(0, key.length - 1) + String.fromCharCode(last + 1);
    }
    return '${key}b';
  }
}
