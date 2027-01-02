import 'dart:convert';
import 'dart:typed_data';

import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

import 'store.dart';

/// Keeps page layouts and pictures in the database (ADR-0005, ADR-0009).
///
/// A scrapbook page is a `canvas` surface. The writing stays the entry's text
/// block, now with a place, and its payload also says how it looks. Each other
/// text box is a `text_box` block, each picture a `picture` block whose
/// payload names its picture, and each drawing box an `ink` block holding its
/// strokes (ADR-0010).
final class SqlPageRepository extends Store implements PageRepository {
  SqlPageRepository(super.database);

  static const _pictureType = 'picture';
  static const _boxType = 'text_box';
  static const _inkType = 'ink';
  static const _payloadVersion = 1;

  @override
  Future<PageLayout> layoutOf(EntityId entryId) async => readLayout('$entryId');

  /// The layout of the page of the entry or template with [ownerId].
  PageLayout readLayout(String ownerId) {
    final surface = read(
      'SELECT id, layout_mode FROM surfaces WHERE owner_id = ?',
      [ownerId],
    ).firstOrNull;
    if (surface == null) return PageLayout.plain;
    final surfaceId = surface['id'];
    final text = read(
      "SELECT * FROM blocks WHERE surface_id = ? AND type = 'text'",
      [surfaceId],
    ).firstOrNull;
    final payload = text == null ? const <String, Object?>{} : _payload(text);
    final format = _format(payload);
    if (surface['layout_mode'] != 'canvas') {
      return PageLayout.plain.formatWriting(format);
    }
    return PageLayout(
      writing: text == null ? null : _placement(text),
      writingStyle: _style(payload),
      writingFormat: format,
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
      drawings: [
        for (final row in read(
          'SELECT * FROM blocks WHERE surface_id = ? AND type = ? '
          'ORDER BY reading_order',
          [surfaceId, _inkType],
        ))
          _drawing(row),
      ],
      order: [
        for (final row in read(
          'SELECT id FROM blocks WHERE surface_id = ? AND type IN (?, ?, ?) '
          'ORDER BY reading_order',
          [surfaceId, _boxType, _pictureType, _inkType],
        ))
          toId(row['id'])!,
      ],
    );
  }

  @override
  Future<void> saveLayout(EntityId entryId, PageLayout layout) async =>
      change(() => writeLayout('$entryId', layout));

  /// Stores [layout] for the entry or template with [ownerId]. Call it in
  /// [change], after its text is saved.
  void writeLayout(String ownerId, PageLayout layout) {
    final surface = read('SELECT id FROM surfaces WHERE owner_id = ?', [
      ownerId,
    ]).firstOrNull;
    if (surface == null) throw StateError('Save the entry first.');
    final surfaceId = surface['id'] as String;
    _formatWriting(surfaceId, layout.writingFormat);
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
        // Only a box from a template has one.
        style.prompt.isEmpty ? null : style.prompt,
      ];
      final isStyled = write(
        "UPDATE blocks SET payload = json_set(payload, '\$.look', ?, "
        "'\$.label', ?, '\$.colour', ?, '\$.language', ?, '\$.prompt', ?) WHERE id = ? "
        "AND (json_extract(payload, '\$.look'), "
        "json_extract(payload, '\$.label'), "
        "json_extract(payload, '\$.colour'), "
        "json_extract(payload, '\$.language'), "
        "json_extract(payload, '\$.prompt')) IS NOT (?, ?, ?, ?, ?)",
        [...values, id, ...values],
      );
      if (_place(id, writing) || isStyled) noteChange(id);
    }

    final boxes = {for (final box in layout.boxes) box.id: box};
    final pictures = {for (final piece in layout.pictures) piece.id: piece};
    final drawings = {
      for (final drawing in layout.drawings) drawing.id: drawing,
    };
    _keep(surfaceId, [
      for (final id in layout.readingOrder)
        if (boxes[id] case final box?)
          (
            '$id',
            _boxType,
            jsonEncode({
              'text': box.text,
              'look': box.style.look.name,
              'label': box.style.label,
              'colour': box.style.colour?.name,
              'language': box.style.language?.name,
              if (box.style.prompt.isNotEmpty) 'prompt': box.style.prompt,
              'format': ?_fromFormat(box.format),
            }),
            box.placement,
          )
        else if (pictures[id] case final piece?)
          (
            '$id',
            _pictureType,
            jsonEncode({'picture': piece.pictureId?.toString()}),
            piece.placement,
          )
        else if (drawings[id] case final drawing?)
          ('$id', _inkType, _inkPayload(drawing), drawing.placement),
    ]);
  }

  /// Keeps [format] with the writing of the entry or page itself.
  void _formatWriting(String surfaceId, TextFormat format) {
    final row = read(
      "SELECT id, payload FROM blocks WHERE surface_id = ? AND type = 'text'",
      [surfaceId],
    ).firstOrNull;
    if (row == null) return;
    final payload = _payload(row);
    // As it is stored: what lies outside the text would come back when the
    // text grows.
    if (_storedFormat(payload) == format) return;
    payload.remove('format');
    if (_fromFormat(format) case final formatting?) {
      payload['format'] = formatting;
    }
    final id = row['id'] as String;
    write('UPDATE blocks SET payload = ? WHERE id = ?', [
      jsonEncode(payload),
      id,
    ]);
    noteChange(id);
  }

  /// Makes the page's boxes and pictures exactly [blocks], given in reading
  /// order as (id, type, payload, place).
  void _keep(
    String surfaceId,
    List<(String, String, String, Placement)> blocks,
  ) {
    // Blocks taken off the page. A picture stays until nothing uses it
    // (PN-DAT-023). The page counts as changed, so that the removal wins over
    // an older copy in a backup.
    final kept = {for (final (id, _, _, _) in blocks) id};
    final before = read(
      'SELECT id, reading_order FROM blocks WHERE surface_id = ? '
      'AND type IN (?, ?, ?)',
      [surfaceId, _boxType, _pictureType, _inkType],
    );
    final orderOf = <String, String>{};
    for (final row in before) {
      final id = row['id'] as String;
      if (kept.contains(id)) {
        orderOf[id] = row['reading_order'] as String;
        continue;
      }
      write('DELETE FROM blocks WHERE id = ?', [id]);
      write('DELETE FROM changes WHERE entity_id = ?', [id]);
      write('DELETE FROM entities WHERE id = ?', [id]);
      noteChange(surfaceId);
    }

    // A new block goes between the ones before and after it, so that one put
    // back with Undo takes its old place. Nothing else is renumbered
    // (ADR-0005).
    var previous =
        read(
              'SELECT max(reading_order) AS key FROM blocks '
              "WHERE surface_id = ? AND type = 'text'",
              [surfaceId],
            ).single['key']
            as String? ??
        'a';
    for (final (index, (id, type, payload, placement)) in blocks.indexed) {
      final isNew = !orderOf.containsKey(id);
      if (isNew) {
        final next = blocks
            .skip(index + 1)
            .map((block) => orderOf[block.$1])
            .nonNulls
            .firstOrNull;
        final key = between(previous, next);
        orderOf[id] = key;
        register(id, 'block');
        write(
          'INSERT INTO blocks (id, surface_id, reading_order, type, '
          'payload_version, payload) VALUES (?, ?, ?, ?, ?, ?)',
          [id, surfaceId, key, type, _payloadVersion, payload],
        );
      }
      previous = orderOf[id]!;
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
    prompt: payload['prompt'] as String? ?? '',
  );

  static TextBox _box(Row row) {
    final payload = _payload(row);
    return TextBox(
      id: toId(row['id'])!,
      placement: _placement(row),
      text: payload['text'] as String? ?? '',
      format: _format(payload),
      style: _style(payload),
    );
  }

  /// Null for plain writing, which has nothing to keep.
  static Map<String, Object?>? _fromFormat(TextFormat format) => format.isEmpty
      ? null
      : {
          'lines': [
            for (final MapEntry(key: number, value: line)
                in format.lines.entries)
              {
                'line': number,
                'kind': line.kind.name,
                if (line.indent > 0) 'indent': line.indent,
                if (line.isDone) 'done': true,
              },
          ],
          'marks': [
            for (final (:start, :end, :mark) in format.marks)
              {'from': start, 'to': end, 'mark': mark.name},
          ],
        };

  /// The formatting of the text in [payload].
  static TextFormat _format(Map<String, Object?> payload) =>
      _storedFormat(payload).fitting(payload['text'] as String? ?? '');

  /// The formatting in [payload]. What this version doesn't know, from a
  /// newer one, is shown as plain writing.
  static TextFormat _storedFormat(Map<String, Object?> payload) {
    final stored = payload['format'];
    if (stored is! Map<String, Object?>) return TextFormat.none;
    final lines = stored['lines'];
    final marks = stored['marks'];
    final kinds = LineKind.values.asNameMap();
    final names = TextMark.values.asNameMap();
    return TextFormat(
      lines: {
        if (lines is List)
          for (final line in lines)
            if (line case {'line': final int number})
              number: LineFormat(
                kind: kinds[line['kind']] ?? LineKind.normal,
                indent: switch (line['indent']) {
                  final int indent => indent.clamp(0, LineFormat.maxIndent),
                  _ => 0,
                },
                isDone: line['done'] == true,
              ),
      },
      marks: [
        if (marks is List)
          for (final range in marks)
            if (range case {
              'from': final int start,
              'to': final int end,
              'mark': final String mark,
            } when names.containsKey(mark))
              (start: start, end: end, mark: names[mark]!),
      ],
    );
  }

  static String _inkPayload(DrawingBox drawing) => jsonEncode({
    'strokes': [
      for (final stroke in drawing.strokes) InkEncoding.encodeStroke(stroke),
    ],
    'labels': [
      for (final label in drawing.labels)
        {'id': '${label.id}', 'x': label.x, 'y': label.y, 'text': label.text},
    ],
  });

  /// A stroke or label that can't be read is left out rather than guessed.
  static DrawingBox _drawing(Row row) {
    final payload = _payload(row);
    final strokes = payload['strokes'];
    final labels = payload['labels'];
    return DrawingBox(
      id: toId(row['id'])!,
      placement: _placement(row),
      strokes: [
        if (strokes is List)
          for (final json in strokes) ?InkEncoding.decodeStroke(json),
      ],
      labels: [
        if (labels is List)
          for (final json in labels)
            if (json case {
              'id': final String id,
              'x': final num x,
              'y': final num y,
              'text': final String text,
            })
              DrawingLabel(
                id: EntityId.parse(id),
                x: x.toDouble(),
                y: y.toDouble(),
                text: text,
              ),
      ],
    );
  }

  static PicturePiece _piece(Row row) {
    final payload = _payload(row);
    final placement = _placement(row);
    final wide = row['pixels_wide'] as int?;
    final high = row['pixels_high'] as int?;
    return PicturePiece(
      id: toId(row['id'])!,
      // None yet for a spot on a template.
      pictureId: toId(payload['picture']),
      // A picture that is missing still keeps the shape of its box.
      aspectRatio: wide != null && high != null && high > 0
          ? wide / high
          : placement.width / placement.height,
      placement: placement,
    );
  }

  /// A reading order key that sorts after [low] and before [high], or after
  /// [low] if [high] is null. Keys are made of the letters a to z, and none
  /// ends in "a", so there is always room for another before it.
  static String between(String low, String? high) {
    const a = 97;
    var key = '';
    for (var i = 0; ; i++) {
      final lowDigit = i < low.length ? low.codeUnitAt(i) - a : 0;
      final highDigit = high == null || i >= high.length
          ? 26
          : high.codeUnitAt(i) - a;
      if (highDigit - lowDigit > 1) {
        return key + String.fromCharCode(a + (lowDigit + highDigit) ~/ 2);
      }
      key += String.fromCharCode(a + lowDigit);
      // Past here, anything after the rest of [low] is before [high].
      if (highDigit > lowDigit) high = null;
    }
  }
}
