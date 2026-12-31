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
