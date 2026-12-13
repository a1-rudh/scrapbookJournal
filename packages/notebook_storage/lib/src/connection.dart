import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';

import 'schema.dart';
import 'vault_exception.dart';

/// Opens the encrypted database at [path] and updates its tables.
///
/// [key] is a password, or the result of [rawKey]. With [isCopy], everything
/// stays in one file, which suits a backup better than a database in use.
Database openEncrypted(String path, String key, {bool isCopy = false}) {
  final database = sqlite3.open(path);
  try {
    // Plain SQLite would ignore the key and save readable notes.
    if (database.select('PRAGMA cipher_version').isEmpty) {
      throw const VaultException(VaultProblem.noEncryption);
    }
    database
      ..execute('PRAGMA key = ${_quoted(key)}')
      // The first read fails if the key is wrong or the file is damaged.
      ..select('SELECT count(*) FROM sqlite_master')
      // Wait a moment if something else is using the file.
      ..execute('PRAGMA busy_timeout = 5000')
      ..execute('PRAGMA foreign_keys = ON')
      // Wait for each save to reach the disk, so that a power cut can't
      // lose it.
      ..execute('PRAGMA journal_mode = ${isCopy ? 'DELETE' : 'WAL'}')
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

/// SQLCipher's way of writing a key that is already random. It is used as it
/// is. Anything else is a password, which SQLCipher turns into a key slowly,
/// with PBKDF2, to make guessing expensive (PN-SEC-009).
String rawKey(Uint8List key) {
  final hex = key.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return "x'$hex'";
}

String _quoted(String text) => "'${text.replaceAll("'", "''")}'";
