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
  late SqlCollectionRepository collections;
  late SqlTrashRepository trash;

  Future<void> open() async {
    vault = await Vault.open(folder, FakeDeviceLock());
    notebooks = SqlNotebookRepository(vault.database);
    journal = SqlJournalRepository(vault.database);
    collections = SqlCollectionRepository(vault.database);
    trash = SqlTrashRepository(vault.database);
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('collections_test');
    await open();
  });
  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  List<String> names(Iterable<Object> things) => [
    for (final thing in things)
      switch (thing) {
        Notebook(:final name) || Collection(:final name) => name,
        JournalEntry(:final title) => title,
        _ => '$thing',
      },
  ];

  Future<List<String>> loose() async => names(
    await journal.page(limit: 100, onlyUnfiled: true, outsideCollections: true),
  );

  int lastChange() =>
      vault.database.select('SELECT max(number) AS n FROM changes').single['n']
          as int;

  group('PN-UI-004 the order of notebook cards', () {
    test('is kept, and pinned ones still come first', () async {
      final start = DateTime.utc(2026, 12, 25);
      final shelf = [
        for (final (day, name) in ['A', 'B', 'C'].indexed)
          Notebook.create(
            name: name,
            now: start.add(Duration(days: day)),
          ),
      ];
      for (final notebook in shelf) {
        await notebooks.save(notebook);
      }
      expect(names(await notebooks.list()), ['C', 'B', 'A']);

      final listed = await notebooks.list();
      for (final moved in Notebook.reorder(listed, 0, 2)) {
        await notebooks.save(moved);
      }
      expect(names(await notebooks.list()), ['B', 'A', 'C']);
      await notebooks.save((await notebooks.find(shelf[0].id))!.pin());
      expect(names(await notebooks.list()), ['A', 'B', 'C']);

      vault.close();
      await open();
      expect(names(await notebooks.list()), ['A', 'B', 'C']);
    });

    test('moving a card counts as a change', () async {
      final notebook = Notebook.create(name: 'A');
      await notebooks.save(notebook);
      final before = lastChange();
      await notebooks.save(notebook.placeAt(3));
      expect(lastChange(), greaterThan(before));
      final moved = lastChange();
      await notebooks.save(notebook.placeAt(3));
      expect(lastChange(), moved, reason: 'it was already there');
    });
  });

  group('PN-UI-006 PN-DAT-008 a collection', () {
    late Collection calculus;
    late Collection trips;
    late Notebook notes;
    late JournalEntry idea;

    setUp(() async {
      calculus = Collection.create(name: 'Calculus');
      trips = Collection.create(name: 'Trips');
      notes = Notebook.create(name: 'Notes');
      idea = JournalEntry.create(title: 'Idea');
      await collections.save(trips);
      await collections.save(calculus);
      await notebooks.save(notes);
      await journal.save(idea);
      await journal.save(JournalEntry.create(title: 'Loose'));
    });

    test('is listed by name, renamed, and found again', () async {
      expect(names(await collections.list()), ['Calculus', 'Trips']);
      await collections.save(calculus.rename('Maths'));
      expect((await collections.find(calculus.id))!.name, 'Maths');
      vault.close();
      await open();
      expect(names(await collections.list()), ['Maths', 'Trips']);
    });

    test('holds notebooks and entries, each in several collections', () async {
      await collections.setCollectionsOf(notes.id, {calculus.id, trips.id});
      await collections.setCollectionsOf(idea.id, {calculus.id});

      expect(names(await collections.notebooksIn(calculus.id)), ['Notes']);
      expect(names(await collections.notebooksIn(trips.id)), ['Notes']);
      expect(names(await collections.entriesIn(calculus.id)), ['Idea']);
      expect(await collections.entriesIn(trips.id), isEmpty);
      expect(await collections.collectionsOf(notes.id), {
        calculus.id,
        trips.id,
      });
      expect(await collections.filed(), {notes.id, idea.id});
      expect(await loose(), ['Loose']);

      await collections.setCollectionsOf(notes.id, {trips.id});
      expect(await collections.notebooksIn(calculus.id), isEmpty);
      expect(await collections.collectionsOf(notes.id), {trips.id});
    });

    test('joining or leaving counts as a change to the collection', () async {
      final before = lastChange();
      await collections.setCollectionsOf(idea.id, {calculus.id});
      expect(lastChange(), greaterThan(before));
      final joined = lastChange();
      await collections.setCollectionsOf(idea.id, {calculus.id});
      expect(lastChange(), joined, reason: 'nothing changed');
    });

    test('PN-DAT-010 in the trash, lets go of what it holds', () async {
      await collections.setCollectionsOf(notes.id, {calculus.id});
      await collections.setCollectionsOf(idea.id, {calculus.id});
      await trash.trashCollection(calculus.id);

      expect(names(await collections.list()), ['Trips']);
      expect(await collections.filed(), isEmpty);
      expect(await collections.collectionsOf(notes.id), isEmpty);
      expect(await loose(), unorderedEquals(['Idea', 'Loose']));
      expect(names(await notebooks.list()), ['Notes']);
      final [item] = await trash.list();
      expect(item.collection!.name, 'Calculus');

      await trash.restore(calculus.id);
      expect(await collections.filed(), {notes.id, idea.id});
    });

    test('PN-DAT-010 deleted forever, deletes nothing it held', () async {
      await collections.setCollectionsOf(notes.id, {calculus.id});
      await collections.setCollectionsOf(idea.id, {calculus.id});
      await trash.trashCollection(calculus.id);
      await trash.deleteForever(calculus.id);

      expect(await trash.list(), isEmpty);
      expect(names(await notebooks.list()), ['Notes']);
      expect(await loose(), unorderedEquals(['Idea', 'Loose']));
      expect(vault.database.select('SELECT * FROM collection_items'), isEmpty);
    });

    test(
      'hides what is in the trash, and drops what is deleted for good',
      () async {
        await collections.setCollectionsOf(idea.id, {calculus.id, trips.id});
        await trash.trashEntry(idea.id);
        expect(await collections.entriesIn(calculus.id), isEmpty);
        await trash.restore(idea.id);
        expect(names(await collections.entriesIn(calculus.id)), ['Idea']);

        await trash.trashEntry(idea.id);
        await trash.deleteForever(idea.id);
        await trash.restore(idea.id);
        expect(await collections.entriesIn(calculus.id), isEmpty);
        expect(await collections.filed(), isEmpty);
        expect(vault.database.select('PRAGMA foreign_key_check'), isEmpty);
      },
    );

    test(
      'is recent when opened here or when something in it changed',
      () async {
        await collections.markOpened(trips.id, DateTime.utc(2000));
        // Opened in 2000: the latest change to Calculus is newer.
        expect(names(await collections.recent()).first, 'Calculus');

        await collections.markOpened(trips.id, DateTime.utc(2100));
        expect(names(await collections.recent()), ['Trips', 'Calculus']);

        await collections.markOpened(trips.id, DateTime.utc(2000));
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await collections.setCollectionsOf(idea.id, {trips.id});
        expect(names(await collections.recent()).first, 'Trips');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await collections.setCollectionsOf(notes.id, {calculus.id});
        expect(names(await collections.recent()).first, 'Calculus');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        await journal.save(idea.edit(text: 'more'));
        expect(
          names(await collections.recent()).first,
          'Trips',
          reason: 'the writing of an entry in it changed',
        );
      },
    );

    test(
      'in the trash, keeps what it held while other collections change',
      () async {
        await collections.setCollectionsOf(idea.id, {calculus.id});
        await trash.trashCollection(calculus.id);
        await collections.setCollectionsOf(idea.id, {trips.id});
        await trash.restore(calculus.id);
        expect(await collections.collectionsOf(idea.id), {
          calculus.id,
          trips.id,
        });
      },
    );

    test('being opened is not a change to the notes', () async {
      final before = lastChange();
      await collections.markOpened(trips.id);
      expect(lastChange(), before);
    });
  });

  test(
    'PN-UI-004 a database from the version before keeps its notebooks',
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
      updateSchema(old, upTo: 3);
      old
        ..execute("INSERT INTO entities (id, type) VALUES ('$id', 'notebook')")
        ..execute(
          'INSERT INTO notebooks (id, name, created_at) '
          "VALUES ('$id', 'Old', 1)",
        )
        ..close();

      await open();
      final [notebook] = await notebooks.list();
      expect(notebook.name, 'Old');
      expect(notebook.position, isNull);
      expect(await collections.list(), isEmpty);
      expect(await collections.filed(), isEmpty);
    },
  );
}
