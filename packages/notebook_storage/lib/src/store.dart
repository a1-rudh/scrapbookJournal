import 'dart:convert';

import 'package:notebook_core/notebook_core.dart';
import 'package:sqlite3/sqlite3.dart';

/// Reading or saving failed, for example because the disk is full.
///
/// SQLite's own errors can quote what was being saved, so they are never
/// passed on (PN-SEC-020). [code] is SQLite's number for the problem.
final class StorageException implements Exception {
  const StorageException(this.code);

  final int code;

  @override
  String toString() => 'StorageException: $code';
}

/// What every repository does with the database.
abstract base class Store {
  Store(this._database);

  final Database _database;

  List<Row> read(String sql, [List<Object?> values = const []]) =>
      _guard(() => _database.select(sql, values));

  /// Like [read], with a name for each value, such as `:id`.
  List<Row> readNamed(String sql, Map<String, Object?> values) => _guard(() {
    final statement = _database.prepare(sql);
    try {
      return statement.selectWith(StatementParameters.named(values));
    } finally {
      statement.close();
    }
  });

  /// Saves everything in [action], or nothing if any of it fails.
  void change(void Function() action) => _guard(() {
    _database.execute('BEGIN IMMEDIATE');
    try {
      action();
      _database.execute('COMMIT');
    } on Object {
      if (!_database.autocommit) _database.execute('ROLLBACK');
      rethrow;
    }
  });

  /// Runs one statement inside [change]. True means it changed something.
  bool write(String sql, List<Object?> values) {
    _database.execute(sql, values);
    return _database.updatedRows > 0;
  }

  /// Makes sure [id] is in the list of everything that has an id
  /// (PN-DAT-004).
  void register(String id, String type) => write(
    'INSERT INTO entities (id, type, version) VALUES (?, ?, 0) '
    'ON CONFLICT DO NOTHING',
    [id, type],
  );

  /// Notes that [id] changed. Only the latest change to each thing is kept,
  /// since sync will send the thing as it is now (PN-SYN-009).
  void noteChange(String id) {
    write('UPDATE entities SET version = version + 1 WHERE id = ?', [id]);
    write('DELETE FROM changes WHERE entity_id = ?', [id]);
    write(
      'INSERT INTO changes (entity_id, version, changed_at) '
      'SELECT id, version, ? FROM entities WHERE id = ?',
      [toMicros(DateTime.now()), id],
    );
  }

  /// Keeps [text] as the writing on the page of the entry or other thing with
  /// [ownerId], and makes the page if there is none. Call it in [change].
  void saveText(String ownerId, String text) {
    final payload = jsonEncode({'text': text});
    final block = read(
      'SELECT b.id FROM surfaces s JOIN blocks b ON b.surface_id = s.id '
      "WHERE s.owner_id = ? AND b.type = 'text'",
      [ownerId],
    ).firstOrNull;
    if (block != null) {
      final id = block['id'] as String;
      // Only the text: the page keeps the writing's look and name there too.
      final isChanged = write(
        "UPDATE blocks SET payload = json_set(payload, '\$.text', ?) "
        "WHERE id = ? AND json_extract(payload, '\$.text') IS NOT ?",
        [text, id, text],
      );
      if (isChanged) noteChange(id);
      return;
    }
    final surfaceId = '${EntityId.generate()}';
    final blockId = '${EntityId.generate()}';
    register(surfaceId, 'surface');
    write(
      'INSERT INTO surfaces (id, owner_id, layout_mode) '
      "VALUES (?, ?, 'paginated')",
      [surfaceId, ownerId],
    );
    noteChange(surfaceId);
    register(blockId, 'block');
    write(
      'INSERT INTO blocks (id, surface_id, reading_order, type, '
      "payload_version, payload) VALUES (?, ?, 'a', 'text', 1, ?)",
      [blockId, surfaceId, payload],
    );
    noteChange(blockId);
  }

  /// Deletes the page of the entry or other thing with [ownerId], with all that
  /// is on it. Call it in [change].
  void deletePage(String ownerId) {
    final parts = [
      for (final row in read(
        'SELECT s.id FROM surfaces s WHERE s.owner_id = ? '
        'UNION ALL SELECT b.id FROM blocks b '
        'JOIN surfaces s ON s.id = b.surface_id WHERE s.owner_id = ?',
        [ownerId, ownerId],
      ))
        row['id'] as String,
    ];
    write(
      'DELETE FROM blocks WHERE surface_id IN '
      '(SELECT id FROM surfaces WHERE owner_id = ?)',
      [ownerId],
    );
    write('DELETE FROM surfaces WHERE owner_id = ?', [ownerId]);
    for (final part in parts) {
      write('DELETE FROM changes WHERE entity_id = ?', [part]);
      write('DELETE FROM entities WHERE id = ?', [part]);
    }
  }

  T _guard<T>(T Function() action) {
    try {
      return action();
    } on SqliteException catch (error) {
      throw StorageException(error.extendedResultCode);
    }
  }
}

int toMicros(DateTime moment) => moment.microsecondsSinceEpoch;

DateTime fromMicros(Object? micros) =>
    DateTime.fromMicrosecondsSinceEpoch(micros! as int, isUtc: true);

EntityId? toId(Object? id) => id == null ? null : EntityId.parse(id as String);

/// The values for the columns `cover`, `cover_x` and `cover_y`.
List<Object?> fromCover(Cover? cover) => [
  cover?.pictureId.toString(),
  cover?.x,
  cover?.y,
];

/// The cover in [row], or null if there is none.
Cover? toCover(Row row) => switch (toId(row['cover'])) {
  null => null,
  final id => Cover(
    pictureId: id,
    x: (row['cover_x'] as num?)?.toDouble() ?? 0,
    y: (row['cover_y'] as num?)?.toDouble() ?? 0,
  ),
};
