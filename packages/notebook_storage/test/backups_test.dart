import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';
import 'package:notebook_storage/src/connection.dart';
import 'package:notebook_storage/src/schema.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'fake_device_lock.dart';

const _password = "it's a long password ✈️";

/// One device with the app on it.
final class _Device {
  _Device(this.folder, this.vault)
    : notebooks = SqlNotebookRepository(vault.database),
      tags = SqlTagRepository(vault.database),
      journal = SqlJournalRepository(vault.database),
      collections = SqlCollectionRepository(vault.database),
      trash = SqlTrashRepository(vault.database),
      pages = SqlPageRepository(vault.database);

  final Directory folder;
  final Vault vault;
  final SqlNotebookRepository notebooks;
  final SqlTagRepository tags;
  final SqlJournalRepository journal;
  final SqlCollectionRepository collections;
  final SqlTrashRepository trash;
  final SqlPageRepository pages;

  Backups get backups => vault.backups;

  static Future<_Device> start(int number) async {
    final folder = Directory.systemTemp.createTempSync('backups_test');
    final vault = await Vault.open(folder, FakeDeviceLock(number));
    addTearDown(() {
      vault.close();
      folder.deleteSync(recursive: true);
    });
    return _Device(folder, vault);
  }

  Future<File> backUp([String password = _password]) async {
    final file = File('${folder.path}/copy.mindscribe');
    if (file.existsSync()) file.deleteSync();
    await backups.make(file, password);
    return file;
  }

  Future<Map<String, String>> writing() async => {
    for (final entry in await journal.page(limit: 1000))
      entry.title: entry.text,
  };

  /// Everything in the notes, to see whether anything changed.
  String everything() => [
    for (final table in [
      'entities',
      'notebooks',
      'tags',
      'entries',
      'collections',
      'attachments',
    ])
      vault.database.select('SELECT * FROM $table ORDER BY id').rows,
    vault.database.select('SELECT * FROM entry_tags').rows,
    vault.database
        .select(
          'SELECT * FROM collection_items ORDER BY collection_id, item_id',
        )
        .rows,
    vault.database.select('SELECT * FROM surfaces ORDER BY id').rows,
    vault.database.select('SELECT * FROM blocks ORDER BY id').rows,
    vault.database
        .select(
          'SELECT entity_id, version, changed_at FROM changes ORDER BY entity_id',
        )
        .rows,
  ].join('\n');
}

List<String> names(List<Notebook> notebooks) => [
  for (final notebook in notebooks) notebook.name,
];

Matcher _fails(BackupProblem problem) => throwsA(
  isA<BackupException>().having((e) => e.problem, 'problem', problem),
);

void main() {
  late _Device phone;
  late _Device pc;

  setUp(() async {
    phone = await _Device.start(1);
    pc = await _Device.start(2);
  });

  test(
    'AT-013 PN-EXP-010 a backup brings every note to a new device',
    () async {
      final travel = Notebook.create(name: "Sam's 旅").pin();
      final old = Notebook.create(name: 'Old').archive();
      final life = Tag.create('life');
      final art = Tag.create('art');
      for (final notebook in [travel, old]) {
        await phone.notebooks.save(notebook);
      }
      for (final tag in [life, art]) {
        await phone.tags.save(tag);
      }
      final entry = JournalEntry.create(
        title: 'Trip',
        text: 'Line one\n"two" 🎉',
        date: JournalDate(2026, 3, 4),
        notebookId: travel.id,
        postItNumber: 7,
      ).edit(upTo: '☕').withMood(Mood.low).withTags([life.id, art.id]);
      await phone.journal.save(entry);

      final file = await phone.backUp();
      expect(await pc.backups.check(file, _password), (
        entries: 1,
        notebooks: 2,
        documents: 0,
      ));
      final result = await pc.backups.restore(file, _password);

      expect(result, (
        addedEntries: 1,
        updatedEntries: 0,
        addedNotebooks: 2,
        addedDocuments: 0,
      ));
      expect(pc.everything(), phone.everything());
      final found = (await pc.journal.find(entry.id))!;
      expect(found.text, entry.text);
      expect(found.tagIds.toList(), [life.id, art.id]);
    },
  );

  group('PN-SEC-004 a backup is encrypted', () {
    test('it holds no readable writing, and is a single file', () async {
      await phone.journal.save(JournalEntry.create(text: 'my secret garden'));
      final file = await phone.backUp();
      final bytes = latin1.decode(file.readAsBytesSync());
      expect(bytes, isNot(contains('secret')));
      expect(bytes, isNot(contains('SQLite format 3')));
      expect(
        phone.folder.listSync().where((f) => f.path.contains('mindscribe-')),
        isEmpty,
      );
    });

    test('it opens only with its password', () async {
      final file = await phone.backUp();
      for (final wrong in ['', 'it', _password.toUpperCase()]) {
        await expectLater(
          pc.backups.restore(file, wrong),
          _fails(BackupProblem.cannotOpen),
        );
      }
    });

    test('PN-SEC-020 an error says only what went wrong', () {
      expect(
        const BackupException(BackupProblem.damaged).toString(),
        'BackupException: damaged',
      );
    });
  });

  group('a file that cannot be restored changes nothing:', () {
    late File file;
    late String before;

    setUp(() async {
      for (var i = 0; i < 60; i++) {
        await phone.journal.save(
          JournalEntry.create(title: '$i', text: 'word ' * 300),
        );
      }
      await pc.journal.save(JournalEntry.create(title: 'Mine', text: 'Here'));
      file = await phone.backUp();
      before = pc.everything();
    });

    Future<void> expectFails(Matcher matcher) async {
      await expectLater(pc.backups.restore(file, _password), matcher);
      expect(pc.everything(), before);
      expect(await pc.backups.canUndoRestore(), isFalse);
    }

    test('PN-EXP-009 one changed byte anywhere is noticed', () async {
      final good = file.readAsBytesSync();
      for (final place in [
        good.length ~/ 3,
        good.length ~/ 2,
        good.length - 1,
      ]) {
        file.writeAsBytesSync([...good]..[place] ^= 1);
        await expectFails(_fails(BackupProblem.damaged));
      }
    });

    test('a file that was cut short', () async {
      final good = file.readAsBytesSync();
      file.writeAsBytesSync(good.sublist(0, good.length ~/ 2));
      await expectFails(throwsA(isA<BackupException>()));
    });

    test('something that is not a backup', () async {
      file.writeAsStringSync('Dear diary' * 1000);
      await expectFails(_fails(BackupProblem.cannotOpen));
    });

    test('a backup from a newer version of the app', () async {
      openEncrypted(file.path, _password, isCopy: true)
        ..userVersion = 999
        ..close();
      await expectFails(_fails(BackupProblem.tooNew));
    });
  });

  group('PN-SYN-010 a restore brings pictures', () {
    late JournalEntry trip;
    late Picture sea;

    setUp(() async {
      trip = JournalEntry.create(title: 'Trip', text: 'The sea');
      await phone.journal.save(trip);
      sea = await phone.pages.addPicture(
        Uint8List.fromList(List.filled(5000, 9)),
        mediaType: 'image/jpeg',
        width: 1200,
        height: 800,
      );
      await phone.pages.saveLayout(
        trip.id,
        PageLayout.plain.withPicture(sea, textBottom: 50),
      );
    });

    test('to a new device', () async {
      await pc.backups.restore(await phone.backUp(), _password);
      expect(pc.everything(), phone.everything());
      expect(
        await pc.pages.layoutOf(trip.id),
        await phone.pages.layoutOf(trip.id),
      );
      expect(await pc.pages.pictureBytes(sea.id), hasLength(5000));
    });

    test('and taking one off a page wins over an older copy', () async {
      await pc.backups.restore(await phone.backUp(), _password);
      final old = await phone.backUp();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final layout = await pc.pages.layoutOf(trip.id);
      await pc.pages.saveLayout(
        trip.id,
        layout.removePiece(layout.pictures.single.id),
      );
      await pc.backups.restore(old, _password);
      expect((await pc.pages.layoutOf(trip.id)).pictures, isEmpty);
    });

    test('but not one that was deleted for good', () async {
      await pc.backups.restore(await phone.backUp(), _password);
      final old = await phone.backUp();
      await pc.trash.trashEntry(trip.id);
      await pc.trash.deleteForever(trip.id);
      expect(await pc.pages.pictureBytes(sea.id), isNull);
      await pc.backups.restore(old, _password);
      expect(await pc.pages.pictureBytes(sea.id), isNull);
      expect(await pc.journal.find(trip.id), isNull);
      expect(pc.vault.database.select('PRAGMA foreign_key_check'), isEmpty);
    });

    test('and undoing the restore takes them away again', () async {
      final before = pc.everything();
      await pc.backups.restore(await phone.backUp(), _password);
      await pc.backups.undoRestore();
      expect(pc.everything(), before);
    });
  });

  group('a restore adds to the notes', () {
    test('and keeps what was written on this device', () async {
      await phone.journal.save(JournalEntry.create(title: 'A', text: 'phone'));
      await pc.journal.save(JournalEntry.create(title: 'B', text: 'pc'));
      final result = await pc.backups.restore(await phone.backUp(), _password);
      expect(await pc.writing(), {'A': 'phone', 'B': 'pc'});
      expect(result.addedEntries, 1);
    });

    test('the copy of an entry that changed last wins as a whole', () async {
      var first = JournalEntry.create(title: 'First', text: 'old');
      var second = JournalEntry.create(title: 'Second', text: 'old');
      await phone.journal.save(first);
      await phone.journal.save(second);
      await pc.backups.restore(await phone.backUp(), _password);

      // The phone changes both. The PC then changes only a title.
      first = first.edit(text: 'new on the phone');
      second = second.edit(title: 'Two', text: 'new on the phone');
      await phone.journal.save(first);
      await phone.journal.save(second);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final mine = (await pc.journal.find(second.id))!;
      await pc.journal.save(mine.edit(title: 'Mine'));

      final file = await phone.backUp();
      final result = await pc.backups.restore(file, _password);
      expect(result, (
        addedEntries: 0,
        updatedEntries: 1,
        addedNotebooks: 0,
        addedDocuments: 0,
      ));
      expect(await pc.writing(), {'First': 'new on the phone', 'Mine': 'old'});

      final after = pc.everything();
      final again = await pc.backups.restore(file, _password);
      expect(again, (
        addedEntries: 0,
        updatedEntries: 0,
        addedNotebooks: 0,
        addedDocuments: 0,
      ));
      expect(pc.everything(), after, reason: 'a second time adds nothing');
      expect(await pc.backups.canUndoRestore(), isTrue);
    });

    test('a tag with the same name becomes one tag', () async {
      final theirs = Tag.create('Life');
      final ours = Tag.create('life');
      await phone.tags.save(theirs);
      await pc.tags.save(ours);
      final entry = JournalEntry.create(text: 'x').withTags([theirs.id]);
      await phone.journal.save(entry);
      await pc.backups.restore(await phone.backUp(), _password);
      expect((await pc.tags.list()).map((tag) => tag.name), ['life']);
      expect((await pc.journal.find(entry.id))!.tagIds, {ours.id});
    });

    test('the app can go on saving afterwards', () async {
      final entry = JournalEntry.create(title: 'A', text: 'one');
      await phone.journal.save(entry);
      await pc.backups.restore(await phone.backUp(), _password);
      await pc.journal.save(entry.edit(text: 'two'));
      expect(await pc.writing(), {'A': 'two'});
    });
  });

  group('PN-HIS-011 a restore respects the trash', () {
    late JournalEntry entry;
    late File file;

    setUp(() async {
      entry = JournalEntry.create(title: 'A', text: 'one');
      await pc.journal.save(entry);
      file = await pc.backUp();
      await Future<void>.delayed(const Duration(milliseconds: 5));
    });

    test('an older backup does not bring back what is in the trash', () async {
      await pc.trash.trashEntry(entry.id);
      final result = await pc.backups.restore(file, _password);
      expect(result.updatedEntries, 0);
      expect(await pc.writing(), isEmpty);
      expect(await pc.trash.list(), hasLength(1));
    });

    test('nor what was deleted forever', () async {
      await pc.trash.trashEntry(entry.id);
      await pc.trash.deleteForever(entry.id);
      final result = await pc.backups.restore(file, _password);
      expect(result, (
        addedEntries: 0,
        updatedEntries: 0,
        addedNotebooks: 0,
        addedDocuments: 0,
      ));
      expect(await pc.writing(), isEmpty);
      expect(await pc.trash.list(), isEmpty);
    });

    test('things moved to the trash later arrive in the trash', () async {
      await phone.backups.restore(file, _password);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await pc.trash.trashEntry(entry.id);
      await phone.backups.restore(await pc.backUp(), _password);
      expect(await phone.writing(), isEmpty);
      expect((await phone.trash.list()).single.id, entry.id);
    });

    test('a delete forever reaches a device that still had it', () async {
      await phone.backups.restore(file, _password);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await pc.trash.trashEntry(entry.id);
      await pc.trash.deleteForever(entry.id);
      final result = await phone.backups.restore(await pc.backUp(), _password);
      expect(result.addedEntries, 0);
      expect(await phone.writing(), isEmpty);
      expect(
        phone.vault.database.select('SELECT * FROM blocks'),
        isEmpty,
        reason: 'its writing is gone there too',
      );
    });

    test('an entry in a notebook deleted forever arrives in none', () async {
      final travel = Notebook.create(name: 'Travel');
      await phone.notebooks.save(travel);
      await pc.backups.restore(await phone.backUp(), _password);
      await pc.trash.trashNotebook(travel.id);
      await pc.trash.deleteForever(travel.id);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final late = JournalEntry.create(title: 'Late', notebookId: travel.id);
      await phone.journal.save(late);

      await pc.backups.restore(await phone.backUp(), _password);
      expect(await pc.notebooks.list(), isEmpty);
      expect((await pc.journal.find(late.id))!.notebookId, isNull);
      expect(pc.vault.database.select('PRAGMA foreign_key_check'), isEmpty);
    });
  });

  group('PN-DAT-008 PN-UI-004 a restore brings collections and card order', () {
    late Collection calculus;
    late Notebook notes;
    late JournalEntry idea;

    setUp(() async {
      calculus = Collection.create(name: 'Calculus');
      notes = Notebook.create(name: 'Notes').placeAt(7);
      idea = JournalEntry.create(title: 'Idea');
      await phone.collections.save(calculus);
      await phone.notebooks.save(notes);
      await phone.journal.save(idea);
      await phone.collections.setCollectionsOf(notes.id, {calculus.id});
      await phone.collections.setCollectionsOf(idea.id, {calculus.id});
    });

    test('to a new device', () async {
      await pc.backups.restore(await phone.backUp(), _password);
      expect(pc.everything(), phone.everything());
      expect((await pc.notebooks.find(notes.id))!.place, 7);
      expect(await pc.collections.filed(), {notes.id, idea.id});
    });

    test('what a collection holds follows its newer copy', () async {
      await pc.backups.restore(await phone.backUp(), _password);
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await pc.collections.setCollectionsOf(idea.id, {});
      await phone.backups.restore(await pc.backUp(), _password);
      expect(await phone.collections.filed(), {notes.id});

      // An older backup changes nothing.
      final old = await phone.backUp();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await phone.collections.setCollectionsOf(idea.id, {calculus.id});
      await phone.backups.restore(old, _password);
      expect(await phone.collections.filed(), {notes.id, idea.id});
    });

    test('a collection deleted forever stays deleted', () async {
      await pc.backups.restore(await phone.backUp(), _password);
      final file = await phone.backUp();
      await Future<void>.delayed(const Duration(milliseconds: 5));
      await pc.trash.trashCollection(calculus.id);
      await pc.trash.deleteForever(calculus.id);
      await pc.backups.restore(file, _password);
      expect(await pc.collections.list(), isEmpty);
      expect(await pc.collections.filed(), isEmpty);

      await phone.backups.restore(await pc.backUp(), _password);
      expect(await phone.collections.list(), isEmpty);
      expect(names(await phone.notebooks.list()), ['Notes']);
      expect(phone.vault.database.select('PRAGMA foreign_key_check'), isEmpty);
    });
  });

  group('a restore can be undone', () {
    test('which brings back exactly what was there', () async {
      final entry = JournalEntry.create(title: 'A', text: 'one');
      await phone.journal.save(entry);
      await pc.journal.save(JournalEntry.create(title: 'B', text: 'pc'));
      final before = pc.everything();
      await pc.backups.restore(await phone.backUp(), _password);
      expect(pc.everything(), isNot(before));
      expect(await pc.backups.canUndoRestore(), isTrue);

      await pc.backups.undoRestore();
      expect(pc.everything(), before);
      expect(await pc.backups.canUndoRestore(), isFalse);
    });

    test('even if the same backup was restored twice', () async {
      await phone.journal.save(JournalEntry.create(title: 'A', text: 'one'));
      await pc.journal.save(JournalEntry.create(title: 'B', text: 'pc'));
      final before = pc.everything();
      final file = await phone.backUp();
      await pc.backups.restore(file, _password);
      await pc.backups.restore(file, _password);
      await pc.backups.undoRestore();
      expect(pc.everything(), before);
    });

    test('but not after writing something new', () async {
      await phone.journal.save(JournalEntry.create(text: 'one'));
      await pc.backups.restore(await phone.backUp(), _password);
      await pc.journal.save(JournalEntry.create(title: 'New', text: 'new'));
      expect(await pc.backups.canUndoRestore(), isFalse);
      await expectLater(pc.backups.undoRestore(), _fails(BackupProblem.failed));
      expect(await pc.writing(), contains('New'));
    });
  });

  test('PN-TBD-014 a reminder comes a week after the last backup', () async {
    final start = DateTime.now();
    DateTime after(int days) => start.add(Duration(days: days, minutes: 1));
    expect(await pc.backups.isDue(after(30)), isFalse, reason: 'no notes');

    await pc.journal.save(JournalEntry.create(text: 'one'));
    expect(await pc.backups.isDue(after(6)), isFalse);
    expect(await pc.backups.isDue(after(8)), isTrue, reason: 'never made one');

    expect(await pc.backups.lastBackup(), isNull);
    final file = File('${pc.folder.path}/one.mindscribe');
    await pc.backups.noteBackup(await pc.backups.make(file, _password));
    expect(await pc.backups.lastBackup(), isNotNull);
    expect(await pc.backups.isDue(after(30)), isFalse, reason: 'no changes');

    await pc.journal.save(JournalEntry.create(text: 'two'));
    expect(await pc.backups.isDue(after(6)), isFalse);
    expect(await pc.backups.isDue(after(8)), isTrue);

    await pc.backups.remindTomorrow(after(8));
    expect(await pc.backups.isDue(after(8)), isFalse);
    expect(await pc.backups.isDue(after(10)), isTrue);
  });

  test('notes and backups from the first version still open', () async {
    const id = '7d0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3d';
    void makeOld(File file, String key) {
      final old = sqlite3.open(file.path)
        ..execute('PRAGMA key = ${"'${key.replaceAll("'", "''")}'"}');
      updateSchema(old, upTo: 1);
      old
        ..execute("INSERT INTO entities (id, type) VALUES ('$id', 'tag')")
        ..execute("INSERT INTO tags (id, name) VALUES ('$id', 'kept')")
        ..execute("INSERT INTO changes VALUES (1, '$id', 1, 5)")
        ..execute('PRAGMA application_id = ${0x4D53626B}')
        ..close();
    }

    final folder = Directory.systemTemp.createTempSync('backups_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    final lock = FakeDeviceLock();
    (await Vault.open(folder, lock)).close();
    final notes = File('${folder.path}/${Vault.databaseFile}')..deleteSync();
    final key = await lock.unlock(
      File('${folder.path}/${Vault.keyFile}').readAsBytesSync(),
    );
    makeOld(notes, rawKey(key));

    final vault = await Vault.open(folder, lock);
    expect((await SqlTagRepository(vault.database).list()).single.name, 'kept');
    expect(await vault.backups.lastBackup(), isNull);
    vault.close();

    final backup = File('${folder.path}/old.mindscribe');
    makeOld(backup, _password);
    await pc.backups.restore(backup, _password);
    expect((await pc.tags.list()).single.name, 'kept');
  });

  test('notes that cannot be opened are set aside, not deleted', () async {
    final folder = Directory.systemTemp.createTempSync('backups_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    (await Vault.open(folder, FakeDeviceLock(1))).close();
    final notes = File('${folder.path}/${Vault.databaseFile}');
    final before = notes.readAsBytesSync();
    await expectLater(
      Vault.open(folder, FakeDeviceLock(2)),
      throwsA(isA<VaultException>()),
    );

    await Vault.setAside(folder);
    (await Vault.open(folder, FakeDeviceLock(2))).close();
    final aside = folder.listSync().whereType<Directory>().single;
    expect(
      File('${aside.path}/${Vault.databaseFile}').readAsBytesSync(),
      before,
    );
    expect(File('${aside.path}/${Vault.keyFile}').existsSync(), isTrue);
  });
}
