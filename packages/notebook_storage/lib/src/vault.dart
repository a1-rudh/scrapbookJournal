import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'device_lock.dart';
import 'schema.dart';
import 'vault_exception.dart';

/// The encrypted database that holds the user's notes.
///
/// A vault is a folder with two files: the database, encrypted by SQLCipher,
/// and the key that opens it, locked by the device (ADR-0007).
final class Vault {
  Vault._(this.database);

  static const databaseFile = 'notes.db';
  static const keyFile = 'notes.key';
  static const _keyLength = 32;

  /// Finishes when the last call to [open] does.
  static Future<void> _lastOpen = Future.value();

  final Database database;

  /// Opens the vault in [folder], or makes a new one if [folder] has none.
  ///
  /// Throws a [VaultException] if there are notes that can't be opened. It
  /// never replaces or deletes an existing key or database, because without
  /// its own key the notes are lost for good.
  static Future<Vault> open(Directory folder, DeviceLock deviceLock) {
    // On Linux and Android, a file lock only keeps out other processes, so
    // calls from this one wait for each other here.
    final vault = _lastOpen.then((_) => _openInTurn(folder, deviceLock));
    _lastOpen = vault.then((_) {}, onError: (_) {});
    return vault;
  }

  static Future<Vault> _openInTurn(
    Directory folder,
    DeviceLock deviceLock,
  ) async {
    await folder.create(recursive: true);
    // If the app is started twice at once, the second one waits here. It must
    // not make a key of its own.
    final turn = await File(
      p.join(folder.path, 'notes.lock'),
    ).open(mode: FileMode.append);
    try {
      await turn.lock(FileLock.blockingExclusive);
      return await _open(folder, deviceLock);
    } finally {
      await turn.close();
    }
  }

  static Future<Vault> _open(Directory folder, DeviceLock deviceLock) async {
    final database = File(p.join(folder.path, databaseFile));
    final keyFile = File(p.join(folder.path, Vault.keyFile));

    final Uint8List key;
    if (await keyFile.exists()) {
      key = await _readKey(keyFile, deviceLock);
    } else if (await database.exists()) {
      throw const VaultException(VaultProblem.keyMissing);
    } else {
      key = await _makeKey(keyFile, deviceLock);
    }
    return Vault._(_openDatabase(database.path, key));
  }

  void close() => database.close();

  static Future<Uint8List> _readKey(File file, DeviceLock deviceLock) async {
    final Uint8List key;
    try {
      key = await deviceLock.unlock(await file.readAsBytes());
    } on Exception {
      throw const VaultException(VaultProblem.keyLocked);
    }
    if (key.length != _keyLength) {
      throw const VaultException(VaultProblem.keyLocked);
    }
    return key;
  }

  /// Makes a random key and stores it locked, before anything is saved with
  /// it.
  static Future<Uint8List> _makeKey(File file, DeviceLock deviceLock) async {
    final random = Random.secure();
    final key = Uint8List.fromList([
      for (var i = 0; i < _keyLength; i++) random.nextInt(256),
    ]);
    final locked = await deviceLock.lock(key);
    // Write it under another name first, so that a crash can't leave half a
    // key behind.
    final draft = File('${file.path}.new');
    await draft.writeAsBytes(locked, flush: true);
    // Read it back, to be sure it will open the notes next time.
    final check = await _readKey(draft, deviceLock);
    for (var i = 0; i < _keyLength; i++) {
      if (check[i] != key[i]) {
        throw const VaultException(VaultProblem.keyLocked);
      }
    }
    await draft.rename(file.path);
    return key;
  }

  static Database _openDatabase(String path, Uint8List key) {
    final database = sqlite3.open(path);
    try {
      // Plain SQLite would ignore the key and save readable notes.
      if (database.select('PRAGMA cipher_version').isEmpty) {
        throw const VaultException(VaultProblem.noEncryption);
      }
      final hex = key.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      database
        ..execute('''PRAGMA key = "x'$hex'"''')
        // The first read fails if the key is wrong or the file is damaged.
        ..select('SELECT count(*) FROM sqlite_master')
        // Wait a moment if something else is using the file.
        ..execute('PRAGMA busy_timeout = 5000')
        ..execute('PRAGMA foreign_keys = ON')
        // Wait for each save to reach the disk, so that a power cut can't
        // lose it.
        ..execute('PRAGMA journal_mode = WAL')
        ..execute('PRAGMA synchronous = FULL')
        // Never write readable temporary files (PN-SEC-019).
        ..execute('PRAGMA temp_store = MEMORY');
      updateSchema(database);
      return database;
    } on SqliteException {
      // The message could quote the key, so don't pass it on (PN-SEC-020).
      database.close();
      throw const VaultException(VaultProblem.unreadable);
    } on VaultException {
      database.close();
      rethrow;
    }
  }
}
