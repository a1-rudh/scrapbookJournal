import 'dart:io';
import 'dart:math';

import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';
import 'package:test/test.dart';

import 'fake_device_lock.dart';

void main() {
  late Directory folder;
  late Vault vault;
  late SqlNotebookRepository notebooks;
  late SqlTagRepository tags;
  late SqlJournalRepository journal;

  Future<void> open() async {
    vault = await Vault.open(folder, FakeDeviceLock());
    notebooks = SqlNotebookRepository(vault.database);
    tags = SqlTagRepository(vault.database);
    journal = SqlJournalRepository(vault.database);
  }

  Future<void> reopen() async {
    vault.close();
    await open();
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('repositories_test');
    await open();
  });
  tearDown(() {
    vault.close();
    folder.deleteSync(recursive: true);
  });

  int version(EntityId id) =>
      vault.database.select('SELECT version FROM entities WHERE id = ?', [
            '$id',
          ]).single['version']
          as int;

  test('PN-DAT-001 a notebook comes back exactly as it was saved', () async {
    final travel = Notebook.create(name: "Sam's 旅 ✈️").pin().archive();
    await notebooks.save(travel);
    await reopen();
    final found = (await notebooks.find(travel.id))!;
    expect(found.name, travel.name);
    expect(found.createdAt, travel.createdAt);
    expect(found.isPinned, isTrue);
    expect(found.isArchived, isTrue);
    expect(await notebooks.list(), isEmpty);
    expect(await notebooks.list(archived: true), hasLength(1));
    expect(await notebooks.find(EntityId.generate()), isNull);
  });

  test('PN-JRN-005 an entry comes back exactly as it was saved', () async {
    final travel = Notebook.create(name: 'Travel');
    final life = Tag.create('life');
    final art = Tag.create('art');
    await notebooks.save(travel);
    await tags.save(life);
    await tags.save(art);
    final entry = JournalEntry.create(
      title: "Robert'); DROP TABLE entries;--",
      text: 'Line one\nLine "two" 🎉\n\n  indented \\ ',
      date: JournalDate(2026, 3, 4),
      notebookId: travel.id,
      postItNumber: 7,
    ).edit(upTo: '☕ coffee').withMood(Mood.low).withTags([life.id, art.id]);
    await journal.save(entry);
    await reopen();

    final found = (await journal.find(entry.id))!;
    expect(found.title, entry.title);
    expect(found.text, entry.text);
    expect(found.date, entry.date);
    expect(found.createdAt, entry.createdAt);
    expect(found.notebookId, travel.id);
    expect(found.mood, Mood.low);
    expect(found.upTo, '☕ coffee');
    expect(found.tagIds.toList(), [life.id, art.id], reason: 'in order');
    expect(found.postItNumber, 7);
    expect(await journal.lastPostItNumber(), 7);
  });

  test('PN-JRN-013 changes replace the old entry, with the same id', () async {
    final life = Tag.create('life');
    await tags.save(life);
    final entry = JournalEntry.create(
      title: 'Trip',
      text: 'First',
    ).withMood(Mood.great).withTags([life.id]);
    await journal.save(entry);
    await journal.save(
      entry.edit(title: '', text: 'Second').withMood(null).withTags(const []),
    );
    final found = (await journal.page(limit: 9)).single;
    expect(found.id, entry.id);
    expect(found.title, isEmpty);
    expect(found.text, 'Second');
    expect(found.mood, isNull);
    expect(found.tagIds, isEmpty);
  });

  test('PN-PER-009 pages cover every entry once, newest first', () async {
    final random = Random(1);
    final books = [
      for (var i = 0; i < 2; i++) Notebook.create(name: 'Notebook $i'),
    ];
    for (final book in books) {
      await notebooks.save(book);
    }
    final all = [
      for (var i = 0; i < 120; i++)
        JournalEntry.create(
          text: '$i',
          // Many entries share a day, and some even the same moment.
          date: JournalDate(2026, 1, 1 + random.nextInt(5)),
          notebookId: [null, books[0].id, books[1].id][random.nextInt(3)],
          now: DateTime.utc(2026, 2, 1, random.nextInt(4)),
        ),
    ];
    for (final entry in all) {
      await journal.save(entry);
    }

    Future<List<EntityId>> read({
      EntityId? notebook,
      bool unfiled = false,
    }) async {
      final found = <JournalEntry>[];
      while (true) {
        final page = await journal.page(
          limit: 7,
          after: found.lastOrNull,
          notebookId: notebook,
          onlyUnfiled: unfiled,
        );
        found.addAll(page);
        if (page.length < 7) return [for (final entry in found) entry.id];
      }
    }

    all.sort(JournalEntry.compareNewestFirst);
    expect(await read(), all.map((e) => e.id));
    expect(
      await read(unfiled: true),
      all.where((e) => e.notebookId == null).map((e) => e.id),
    );
    expect(
      await read(notebook: books[0].id),
      all.where((e) => e.notebookId == books[0].id).map((e) => e.id),
    );
  });

  test('tags are kept, in alphabetical order', () async {
    for (final name in ['work', 'Art', 'life']) {
      await tags.save(Tag.create(name));
    }
    await reopen();
    expect((await tags.list()).map((tag) => tag.name), ['Art', 'life', 'work']);
  });

  test('PN-SYN-009 only real changes count as changes', () async {
    final entry = JournalEntry.create(text: 'First');
    await journal.save(entry);
    expect(version(entry.id), 1);
    await journal.save(entry);
    expect(version(entry.id), 1, reason: 'nothing changed');
    await journal.save(entry.edit(title: 'Trip'));
    expect(version(entry.id), 2);

    final rows = vault.database.select(
      'SELECT version FROM changes WHERE entity_id = ?',
      ['${entry.id}'],
    );
    expect(rows.single['version'], 2);
  });

  test(
    'a failed save changes nothing, and its error holds no writing',
    () async {
      final entry = JournalEntry.create(title: 'Trip', text: 'Before');
      await journal.save(entry);
      // A tag that isn't stored can't be used.
      final broken = entry.edit(title: 'My secret').withTags([
        EntityId.generate(),
      ]);
      await expectLater(
        journal.save(broken),
        throwsA(
          isA<StorageException>().having(
            (e) => '$e',
            'PN-SEC-020 message',
            isNot(contains('secret')),
          ),
        ),
      );
      expect((await journal.find(entry.id))!.title, 'Trip');
      // The next save still works.
      await journal.save(entry.edit(title: 'Road trip'));
      expect((await journal.find(entry.id))!.title, 'Road trip');
    },
  );

  test('two app starts at the same moment share one key', () async {
    final fresh = Directory('${folder.path}/fresh');
    final vaults = await Future.wait([
      Vault.open(fresh, FakeDeviceLock()),
      Vault.open(fresh, FakeDeviceLock()),
    ]);
    await SqlTagRepository(vaults[0].database).save(Tag.create('life'));
    expect(await SqlTagRepository(vaults[1].database).list(), hasLength(1));
    for (final vault in vaults) {
      vault.close();
    }
  });
}
