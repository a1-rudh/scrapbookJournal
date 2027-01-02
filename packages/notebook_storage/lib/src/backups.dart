import 'dart:io';
import 'dart:isolate';

import 'package:sqlite3/sqlite3.dart';

import 'backup_exception.dart';
import 'connection.dart';
import 'merge.dart';
import 'store.dart';
import 'vault_exception.dart';

/// How much is in a backup.
typedef BackupContents = ({int entries, int notebooks, int documents});

/// Makes and restores backups: one file with all the notes, encrypted with a
/// password (PN-SEC-004, PN-EXP-006, ADR-0008).
///
/// The slow work runs on another thread, with its own connection to the
/// database, so that the app stays responsive.
class Backups {
  /// [path] and [key] open the same database as [database].
  Backups(Database database, {required String path, required String key})
    : _store = _FactStore(database),
      _path = path,
      _key = key;

  /// How long after the last backup the app may ask for a new one.
  static const reminderAfter = Duration(days: 7);

  final _FactStore _store;
  final String _path;
  final String _key;

  /// The notes as they were before the last restore, locked with the vault's
  /// own key.
  File get _safetyCopy => File('$_path.before-restore');

  /// Writes a backup to [target], then opens it again to check every page of
  /// it (PN-EXP-009).
  ///
  /// Call [noteBackup] with the result once the file is where the user wants
  /// it.
  Future<int> make(File target, String password) =>
      _inBackground(_make, (_path, _key, target.path, password));

  /// Checks the backup in [file] and says what is in it.
  ///
  /// [file] must be the app's own copy, because it may be changed: a backup
  /// from an older version of the app is updated.
  Future<BackupContents> check(File file, String password) =>
      _inBackground(_check, (file.path, password));

  /// Adds what is in the backup to the notes. If something is in both, the
  /// one that changed last is kept. Either all of it is added or none.
  ///
  /// See [check] about [file].
  Future<MergeResult> restore(File file, String password) => _inBackground(
    _restore,
    (_path, _key, file.path, password, _safetyCopy.path),
  );

  /// Whether [undoRestore] can bring back the notes from before the last
  /// restore. Not once something has been written since: that would be lost.
  Future<bool> canUndoRestore() async =>
      _store.fact(_restoredFact) != null &&
      _store.fact(_restoredFact) == _store.lastChange() &&
      await _safetyCopy.exists();

  Future<void> undoRestore() async {
    if (!await canUndoRestore()) {
      throw const BackupException(BackupProblem.failed);
    }
    await _inBackground(_undo, (_path, _key, _safetyCopy.path));
    await _safetyCopy.delete();
  }

  Future<DateTime?> lastBackup() async {
    final moment = _store.fact(_backupAtFact);
    return moment == null ? null : fromMicros(moment);
  }

  /// Remembers that the backup up to [change], from [make], is in a safe
  /// place.
  Future<void> noteBackup(int change) async => _store.change(() {
    _store
      ..setFact(_backupAtFact, toMicros(DateTime.now()))
      ..setFact(_backupChangeFact, change);
  });

  /// Whether to suggest a backup: something changed since the last one, and
  /// that one is more than a week old.
  Future<bool> isDue([DateTime? now]) async {
    final moment = toMicros(now ?? DateTime.now());
    if (moment < (_store.fact(_remindAtFact) ?? 0)) return false;
    final change = _store.lastChange();
    if (change == null || change == _store.fact(_backupChangeFact)) {
      return false;
    }
    final since = _store.fact(_backupAtFact) ?? _store.firstEntryAt();
    return since != null && moment - since > reminderAfter.inMicroseconds;
  }

  /// Stops [isDue] from asking again for a day.
  Future<void> remindTomorrow([DateTime? now]) async => _store.change(() {
    final tomorrow = (now ?? DateTime.now()).add(const Duration(days: 1));
    _store.setFact(_remindAtFact, toMicros(tomorrow));
  });

  // These run on another thread, so they can't use the fields above.

  static int _make((String, String, String, String) job) {
    final (path, key, target, password) = job;
    final vault = openEncrypted(path, key);
    final BackupContents contents;
    final int change;
    try {
      contents = _contents(vault);
      change = _lastChange(vault) ?? 0;
      _export(vault, target, password);
    } finally {
      vault.close();
    }
    // A note saved by the app while this ran may be in the backup too.
    final copied = _check((target, password));
    if (copied.entries < contents.entries ||
        copied.notebooks < contents.notebooks ||
        copied.documents < contents.documents) {
      throw const BackupException(BackupProblem.failed);
    }
    return change;
  }

  static BackupContents _check((String, String) job) {
    final backup = _openBackup(job.$1, job.$2);
    try {
      return _contents(backup);
    } finally {
      backup.close();
    }
  }

  static MergeResult _restore((String, String, String, String, String) job) {
    final (path, key, backup, password, safetyCopy) = job;
    // Checks the file and updates its tables.
    _openBackup(backup, password).close();
    final vault = openEncrypted(path, key);
    try {
      // Write it under another name first, so that a crash can't leave half a
      // copy behind.
      final draft = File('$safetyCopy.new');
      if (draft.existsSync()) draft.deleteSync();
      final change = _lastChange(vault);
      _export(vault, draft.path, key);
      vault.execute('ATTACH ? AS other KEY ?', [backup, password]);
      return _inTransaction(vault, () {
        // Something saved since the safety copy would be lost by an undo.
        if (_lastChange(vault) != change) {
          throw const BackupException(BackupProblem.failed);
        }
        final result = mergeOther(vault);
        // If the notes already had everything, an earlier restore can still be
        // undone, so keep its safety copy.
        final last = _lastChange(vault);
        if (last == change) {
          draft.deleteSync();
        } else {
          draft.renameSync(safetyCopy);
          _setFact(vault, _restoredFact, last);
        }
        return result;
      });
    } finally {
      vault.close();
    }
  }

  static void _undo((String, String, String) job) {
    final (path, key, safetyCopy) = job;
    openEncrypted(safetyCopy, key, isCopy: true).close();
    final vault = openEncrypted(path, key);
    try {
      vault.execute('ATTACH ? AS other KEY ?', [safetyCopy, key]);
      _inTransaction(vault, () {
        replaceWithOther(vault);
        vault.execute('DELETE FROM device_facts WHERE name = ?', [
          _restoredFact,
        ]);
      });
    } finally {
      vault.close();
    }
  }

  /// Copies everything in [vault] to a new file that opens with [key].
  static void _export(Database vault, String target, String key) {
    vault
      ..execute('ATTACH ? AS copy KEY ?', [target, key])
      ..select("SELECT sqlcipher_export('copy')")
      // These are about this device, not about the notes.
      ..execute('DELETE FROM copy.device_facts')
      ..execute('PRAGMA copy.user_version = ${vault.userVersion}')
      ..execute('PRAGMA copy.application_id = $_backupId')
      ..execute('DETACH copy');
  }

  static Database _openBackup(String path, String password) {
    final Database backup;
    try {
      backup = openEncrypted(path, password, isCopy: true);
    } on VaultException catch (error) {
      throw BackupException(switch (error.problem) {
        VaultProblem.tooNew => BackupProblem.tooNew,
        VaultProblem.unreadable => BackupProblem.cannotOpen,
        _ => BackupProblem.failed,
      });
    }
    try {
      final id = backup.select('PRAGMA application_id').single.values.single;
      if (id != _backupId) {
        throw const BackupException(BackupProblem.cannotOpen);
      }
      // The first finds changed bytes and the others a broken structure. Each
      // lists what is wrong.
      if (backup.select('PRAGMA cipher_integrity_check').isNotEmpty ||
          backup.select('PRAGMA quick_check').single.values.single != 'ok' ||
          backup.select('PRAGMA foreign_key_check').isNotEmpty) {
        throw const BackupException(BackupProblem.damaged);
      }
      return backup;
    } on SqliteException {
      backup.close();
      throw const BackupException(BackupProblem.damaged);
    } on BackupException {
      backup.close();
      rethrow;
    }
  }

  static BackupContents _contents(Database database) {
    int count(String table) =>
        database.select('SELECT count(*) FROM $table').single.values.single!
            as int;
    return (
      entries: count('entries'),
      notebooks: count('notebooks'),
      documents: count('documents'),
    );
  }

  static T _inTransaction<T>(Database database, T Function() action) {
    database.execute('BEGIN IMMEDIATE');
    try {
      final result = action();
      database.execute('COMMIT');
      return result;
    } on Object {
      if (!database.autocommit) database.execute('ROLLBACK');
      rethrow;
    }
  }

  static Future<R> _inBackground<J, R>(R Function(J) work, J job) async {
    try {
      return await Isolate.run(() => work(job));
    } on BackupException {
      rethrow;
    } on Object {
      // SQLite's errors could quote the password or the notes (PN-SEC-020).
      throw const BackupException(BackupProblem.failed);
    }
  }
}

/// Marks a file as one of our backups: "MSbk" as a number.
const _backupId = 0x4D53626B;

const _backupAtFact = 'backup_at';
const _backupChangeFact = 'backup_change';
const _remindAtFact = 'remind_at';
const _restoredFact = 'restored_change';

int? _lastChange(Database database) =>
    database.select('SELECT max(number) FROM changes').single.values.single
        as int?;

void _setFact(Database database, String name, int? value) => database.execute(
  'INSERT OR REPLACE INTO device_facts (name, value) VALUES (?, ?)',
  [name, value],
);

/// Small numbers the app remembers about this device.
final class _FactStore extends Store {
  _FactStore(this._database) : super(_database);

  final Database _database;

  int? fact(String name) =>
      read('SELECT value FROM device_facts WHERE name = ?', [
            name,
          ]).firstOrNull?['value']
          as int?;

  void setFact(String name, int value) => _setFact(_database, name, value);

  int? lastChange() =>
      read('SELECT max(number) AS last FROM changes').single['last'] as int?;

  int? firstEntryAt() =>
      read('SELECT min(created_at) AS first FROM entries').single['first']
          as int?;
}
