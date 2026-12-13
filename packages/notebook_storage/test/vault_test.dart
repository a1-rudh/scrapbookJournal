import 'dart:convert';
import 'dart:io';

import 'package:notebook_storage/notebook_storage.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'fake_device_lock.dart';

const _secret = 'The secret garden is behind the old library';

void main() {
  late Directory folder;
  late File database;
  late File key;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('vault_test');
    database = File(p.join(folder.path, Vault.databaseFile));
    key = File(p.join(folder.path, Vault.keyFile));
  });
  tearDown(() => folder.deleteSync(recursive: true));

  Future<Vault> open([int device = 1]) =>
      Vault.open(folder, FakeDeviceLock(device));

  void write(Vault vault, String name) => vault.database
    ..execute("INSERT INTO entities (id, type) VALUES (?, 'tag')", [name])
    ..execute('INSERT INTO tags (id, name) VALUES (?, ?)', [name, name]);

  List<Object?> read(Vault vault) => [
    for (final row in vault.database.select('SELECT name FROM tags'))
      row['name'],
  ];

  Future<void> expectProblem(VaultProblem problem, [int device = 1]) =>
      expectLater(
        open(device),
        throwsA(
          isA<VaultException>().having((e) => e.problem, 'problem', problem),
        ),
      );

  test('notes are still there after closing and opening again', () async {
    final first = await open();
    write(first, _secret);
    first.close();

    final second = await open();
    expect(read(second), [_secret]);
    second.close();
  });

  group('PN-SEC-001 PN-SEC-002 the files cannot be read', () {
    test('no file holds the writing, even while it is open', () async {
      final vault = await open();
      write(vault, _secret);
      final files = folder.listSync().whereType<File>().toList();
      // The database, its log and index, and the key.
      expect(files.length, greaterThanOrEqualTo(3));
      for (final file in files) {
        final bytes = latin1.decode(file.readAsBytesSync());
        expect(bytes, isNot(contains('secret garden')));
        expect(bytes, isNot(contains('SQLite format 3')));
      }
      vault.close();
    });

    test('AT-014 a copied database does not open without its key', () async {
      final vault = await open();
      write(vault, _secret);
      vault.close();

      final plain = sqlite3.open(database.path);
      expect(
        () => plain.select('SELECT * FROM tags'),
        throwsA(isA<SqliteException>()),
      );
      plain.close();
      await expectProblem(VaultProblem.keyLocked, 2);
    });

    test('PN-SEC-025 a changed file is noticed', () async {
      final vault = await open();
      for (var i = 0; i < 500; i++) {
        write(vault, '$_secret $i');
      }
      vault.close();
      final bytes = database.readAsBytesSync();
      bytes[100] ^= 1;
      database.writeAsBytesSync(bytes);
      await expectProblem(VaultProblem.unreadable);
    });
  });

  group('a key is never replaced', () {
    test('if the key file is missing', () async {
      (await open()).close();
      key.deleteSync();
      final before = database.readAsBytesSync();

      await expectProblem(VaultProblem.keyMissing);
      expect(key.existsSync(), isFalse);
      expect(database.readAsBytesSync(), before);
    });

    test('if the device refuses to open it', () async {
      (await open()).close();
      final before = key.readAsBytesSync();

      await expectProblem(VaultProblem.keyLocked, 2);
      expect(key.readAsBytesSync(), before);
      (await open()).close();
    });

    test('if the app stopped before it made the database', () async {
      (await open()).close();
      final before = key.readAsBytesSync();
      database.deleteSync();

      (await open()).close();
      expect(key.readAsBytesSync(), before);
    });
  });

  test('every vault has its own key', () async {
    (await open()).close();
    final other = Directory.systemTemp.createTempSync('vault_test');
    addTearDown(() => other.deleteSync(recursive: true));
    (await Vault.open(other, FakeDeviceLock())).close();
    expect(
      File(p.join(other.path, Vault.keyFile)).readAsBytesSync(),
      isNot(key.readAsBytesSync()),
    );
  });

  test('notes from a newer version of the app are left alone', () async {
    final vault = await open();
    vault.database.userVersion = 999;
    vault.close();
    await expectProblem(VaultProblem.tooNew);
  });

  test('PN-SEC-020 an error says only what went wrong', () {
    expect(
      const VaultException(VaultProblem.unreadable).toString(),
      'VaultException: unreadable',
    );
  });

  test('PN-PER-009 a page of entries comes straight from an index', () async {
    final vault = await open();
    for (final filter in [
      '',
      'WHERE notebook_id = 1',
      'WHERE notebook_id IS NULL',
    ]) {
      final plan = vault.database.select(
        'EXPLAIN QUERY PLAN SELECT * FROM entries $filter '
        'ORDER BY date DESC, created_at DESC, id LIMIT 50',
      );
      expect(plan, hasLength(1), reason: 'sorts every entry: $filter');
      expect(plan.single['detail'], contains('USING INDEX'));
    }
    vault.close();
  });

  test('full-text search is built in, for P7', () async {
    final vault = await open();
    vault.database
      ..execute('CREATE VIRTUAL TABLE temp.words USING fts5 (text)')
      ..execute('INSERT INTO temp.words VALUES (?)', [_secret]);
    expect(
      vault.database.select("SELECT * FROM temp.words WHERE words MATCH 'old'"),
      hasLength(1),
    );
    vault.close();
  });
}
