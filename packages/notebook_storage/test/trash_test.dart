import 'dart:io';

import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';
import 'package:notebook_storage/src/connection.dart';
import 'package:notebook_storage/src/schema.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'fake_device_lock.dart';

void main() {
  late Directory folder;
  late Vault vault;
  late SqlNotebookRepository notebooks;
  late SqlJournalRepository journal;
  late SqlTrashRepository trash;

  Future<void> open() async {
    vault = await Vault.open(folder, FakeDeviceLock());
    notebooks = SqlNotebookRepository(vault.database);
    journal = SqlJournalRepository(vault.database);
    trash = SqlTrashRepository(vault.database);
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('trash_test');
    await open();
  });
  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  Future<List<String>> titles({
    EntityId? notebookId,
    bool onlyUnfiled = false,
  }) async => [
    for (final entry in await journal.page(
      limit: 100,
      notebookId: notebookId,
      onlyUnfiled: onlyUnfiled,
    ))
      entry.title,
  ];

  String state(EntityId id) =>
      vault.database.select('SELECT state FROM entities WHERE id = ?', [
            '$id',
          ]).single['state']
          as String;

  int lastChange() =>
      vault.database.select('SELECT max(number) AS n FROM changes').single['n']
          as int;

  group('PN-HIS-010 PN-UI-014 an entry in the trash', () {
    test('is hidden, listed in the trash, and comes back as it was', () async {
      final entry = JournalEntry.create(title: 'Gone', text: 'words');
      await journal.save(entry);
      await journal.save(JournalEntry.create(title: 'Kept'));
      final before = lastChange();

      await trash.trashEntry(entry.id);
      expect(await titles(), ['Kept']);
      expect(await journal.find(entry.id), isNull);
      expect(lastChange(), greaterThan(before), reason: 'it is a change');
      final [item] = await trash.list();
      expect(item.entry!.title, 'Gone');
      expect(item.id, entry.id);

      await trash.restore(entry.id);
      expect((await journal.find(entry.id))!.text, 'words');
      expect(await trash.list(), isEmpty);
      expect(state(entry.id), 'active');
    });

    test('PN-HIS-012 is gone for good only when deleted forever', () async {
      final entry = JournalEntry.create(title: 'Gone', text: 'secret words');
      await journal.save(entry);
      await trash.trashEntry(entry.id);
      await trash.deleteForever(entry.id);

      expect(await trash.list(), isEmpty);
      expect(await journal.find(entry.id, includeTrashed: true), isNull);
      expect(state(entry.id), 'purged', reason: 'PN-DAT-036 a marker stays');
      for (final table in ['entries', 'surfaces', 'blocks', 'entry_tags']) {
        expect(vault.database.select('SELECT * FROM $table'), isEmpty);
      }
      expect(
        vault.database.select('SELECT * FROM entities'),
        hasLength(1),
        reason: 'only the marker',
      );
    });

    test('only something in the trash can be deleted forever', () async {
      final entry = JournalEntry.create(title: 'Here');
      await journal.save(entry);
      await trash.deleteForever(entry.id);
      expect(await titles(), ['Here']);
    });
  });

  group('PN-DAT-009 a notebook in the trash', () {
    late Notebook travel;
    late JournalEntry chosen;
    late JournalEntry kept;

    setUp(() async {
      travel = Notebook.create(name: 'Travel');
      await notebooks.save(travel);
      chosen = JournalEntry.create(title: 'Chosen', notebookId: travel.id);
      kept = JournalEntry.create(title: 'Kept', notebookId: travel.id);
      await journal.save(chosen);
      await journal.save(kept);
      await trash.trashNotebook(travel.id, entries: {chosen.id});
    });

    test('takes only the chosen entries with it', () async {
      expect(await notebooks.list(), isEmpty);
      expect(await notebooks.find(travel.id), isNull);
      expect(await titles(), ['Kept']);
      expect(await titles(onlyUnfiled: true), ['Kept']);
      expect(
        (await journal.find(kept.id))!.notebookId,
        travel.id,
        reason: 'PN-HIS-011 it still points to its notebook',
      );
      final [item] = await trash.list();
      expect(item.notebook!.name, 'Travel');
      expect(item.entryCount, 1);
    });

    test('comes back with the entries that went with it', () async {
      await trash.restore(travel.id);
      expect(await notebooks.list(), hasLength(1));
      expect(
        await titles(notebookId: travel.id),
        unorderedEquals(['Kept', 'Chosen']),
      );
      expect(await titles(onlyUnfiled: true), isEmpty);
      expect(await trash.list(), isEmpty);
    });

    test('deleted forever, leaves its other entries in no notebook', () async {
      await trash.deleteForever(travel.id);
      expect(await titles(), ['Kept']);
      expect((await journal.find(kept.id))!.notebookId, isNull);
      expect(await journal.find(chosen.id, includeTrashed: true), isNull);
      expect(state(travel.id), 'purged');
      expect(state(chosen.id), 'purged');
    });

    test('an entry outside it is never taken with it', () async {
      final other = JournalEntry.create(title: 'Other');
      await journal.save(other);
      final notebook = Notebook.create(name: 'Empty');
      await notebooks.save(notebook);
      await trash.trashNotebook(notebook.id, entries: {other.id});
      expect(await titles(), containsAll(['Other']));
    });
  });

  test('emptying the trash deletes everything in it for good', () async {
    final travel = Notebook.create(name: 'Travel');
    await notebooks.save(travel);
    final inside = JournalEntry.create(title: 'Inside', notebookId: travel.id);
    final alone = JournalEntry.create(title: 'Alone');
    final kept = JournalEntry.create(title: 'Kept');
    for (final entry in [inside, alone, kept]) {
      await journal.save(entry);
    }
    await trash.trashNotebook(travel.id, entries: {inside.id});
    await trash.trashEntry(alone.id);
    expect(await trash.list(), hasLength(2));

    await trash.empty();
    expect(await trash.list(), isEmpty);
    expect(await titles(), ['Kept']);
    for (final id in [travel.id, inside.id, alone.id]) {
      expect(state(id), 'purged');
    }
  });

  test('the trash lists the latest first', () async {
    final start = DateTime.utc(2026, 12, 1);
    final first = JournalEntry.create(title: 'First');
    final second = JournalEntry.create(title: 'Second');
    await journal.save(first);
    await journal.save(second);
    await trash.trashEntry(first.id, now: start);
    await trash.trashEntry(second.id, now: start.add(const Duration(hours: 1)));
    final items = await trash.list();
    expect(items.map((item) => item.entry!.title), ['Second', 'First']);
    expect(items.last.trashedAt, start);
  });

  test('PN-TBD-011 a reminder comes three weeks after the oldest', () async {
    final start = DateTime.now();
    DateTime after(int days) => start.add(Duration(days: days, minutes: 1));
    expect(await trash.isReminderDue(after(100)), isFalse, reason: 'empty');

    final entry = JournalEntry.create(title: 'Gone');
    await journal.save(entry);
    await trash.trashEntry(entry.id, now: start);
    expect(await trash.isReminderDue(after(20)), isFalse);
    expect(await trash.isReminderDue(after(21)), isTrue);

    await trash.remindLater(after(21));
    expect(await trash.isReminderDue(after(30)), isFalse);
    expect(await trash.isReminderDue(after(42)), isTrue);

    await trash.empty();
    expect(await trash.isReminderDue(after(100)), isFalse);
  });

  test(
    'notes from the second version open, with nothing in the trash',
    () async {
      const id = '7d0f5c0e-3a52-4b0e-9d1c-0a4c5a1b2c3d';
      final lock = FakeDeviceLock();
      final key = await lock.unlock(
        File('${folder.path}/${Vault.keyFile}').readAsBytesSync(),
      );
      vault.close();
      final notes = File('${folder.path}/${Vault.databaseFile}')..deleteSync();
      for (final extra in ['-wal', '-shm']) {
        final file = File('${notes.path}$extra');
        if (file.existsSync()) file.deleteSync();
      }
      final old = sqlite3.open(notes.path)
        ..execute('PRAGMA key = "${rawKey(key)}"');
      updateSchema(old, upTo: 2);
      old
        ..execute("INSERT INTO entities (id, type) VALUES ('$id', 'entry')")
        ..execute(
          'INSERT INTO entries (id, title, date, created_at) '
          "VALUES ('$id', 'Old', '2026-12-01', 1)",
        )
        ..close();

      await open();
      expect(await titles(), ['Old']);
      expect(await trash.list(), isEmpty);
      await trash.trashEntry(EntityId.parse(id));
      expect(await titles(), isEmpty);
      expect(await trash.list(), hasLength(1));
    },
  );
}
