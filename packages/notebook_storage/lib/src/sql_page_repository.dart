import 'dart:convert';
import 'dart:typed_data';

import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'store.dart';

/// Keeps page layouts and pictures in the database (ADR-0005, ADR-0009).
///
/// A scrapbook page is a `canvas` surface. The writing stays the entry's text
/// block, now with a place, and its payload also says how it looks. Each other
/// text box is a `text_box` block, and each picture a `picture` block whose
/// payload names its picture.
final class SqlPageRepository extends Store implements PageRepository {
  SqlPageRepository(super.database);

  static const _pictureType = 'picture';
  static const _boxType = 'text_box';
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
      writingStyle: text == null ? const BoxStyle() : _style(_payload(text)),
      boxes: [
        for (final row in read(
          'SELECT * FROM blocks WHERE surface_id = ? AND type = ? '
          'ORDER BY reading_order',
          [surfaceId, _boxType],
        ))
          _box(row),
      ],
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
        if (text != null) {
          final id = text['id'] as String;
          final style = layout.writingStyle;
          final values = [
            style.look.name,
            style.label,
            style.colour?.name,
            style.language?.name,
          ];
          final isStyled = write(
            "UPDATE blocks SET payload = json_set(payload, '\$.look', ?, "
            "'\$.label', ?, '\$.colour', ?, '\$.language', ?) WHERE id = ? "
            "AND (json_extract(payload, '\$.look'), "
            "json_extract(payload, '\$.label'), "
            "json_extract(payload, '\$.colour'), "
            "json_extract(payload, '\$.language')) IS NOT (?, ?, ?, ?)",
            [...values, id, ...values],
          );
          if (_place(id, writing) || isStyled) noteChange(id);
        }

        _keep(surfaceId, _boxType, [
          for (final box in layout.boxes)
            (
              '${box.id}',
              jsonEncode({
                'text': box.text,
                'look': box.style.look.name,
                'label': box.style.label,
                'colour': box.style.colour?.name,
                'language': box.style.language?.name,
              }),
              box.placement,
            ),
        ]);
        _keep(surfaceId, _pictureType, [
          for (final piece in layout.pictures)
            (
              '${piece.id}',
              jsonEncode({'picture': '${piece.pictureId}'}),
              piece.placement,
            ),
        ]);
      });

  /// Makes the page's blocks of [type] exactly [blocks]: (id, payload, place).
  void _keep(
    String surfaceId,
    String type,
    List<(String, String, Placement)> blocks,
  ) {
    // Blocks taken off the page. A picture stays until nothing uses it
    // (PN-DAT-023). The page counts as changed, so that the removal wins over
    // an older copy in a backup.
    final kept = {for (final (id, _, _) in blocks) id};
    final before = read(
      'SELECT id FROM blocks WHERE surface_id = ? AND type = ?',
      [surfaceId, type],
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
    for (final (id, payload, placement) in blocks) {
      final isNew = !existing.contains(id);
      if (isNew) {
        register(id, 'block');
        last = _after(last);
        write(
          'INSERT INTO blocks (id, surface_id, reading_order, type, '
          'payload_version, payload) VALUES (?, ?, ?, ?, ?, ?)',
          [id, surfaceId, last, type, _payloadVersion, payload],
        );
      }
      final isRewritten = write(
        'UPDATE blocks SET payload = ? WHERE id = ? AND payload IS NOT ?',
        [payload, id, payload],
      );
      if (_place(id, placement) || isNew || isRewritten) noteChange(id);
    }
  }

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

  static Map<String, Object?> _payload(Row row) =>
      jsonDecode(row['payload'] as String? ?? '{}') as Map<String, Object?>;

  /// A look this version doesn't know, from a newer one, shows as lined; an
  /// unknown colour or language as none.
  static BoxStyle _style(Map<String, Object?> payload) => BoxStyle(
    look: BoxLook.values.asNameMap()[payload['look']] ?? BoxLook.lined,
    label: payload['label'] as String? ?? '',
    colour: BoxColour.values.asNameMap()[payload['colour']],
    language: CodeLanguage.values.asNameMap()[payload['language']],
  );

  static TextBox _box(Row row) {
    final payload = _payload(row);
    return TextBox(
      id: toId(row['id'])!,
      placement: _placement(row),
      text: payload['text'] as String? ?? '',
      style: _style(payload),
    );
  }

  static PicturePiece _piece(Row row) {
    final payload = _payload(row);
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
