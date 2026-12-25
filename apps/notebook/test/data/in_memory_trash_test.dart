import 'package:flutter_test/flutter_test.dart';
import 'package:notebook/src/data/in_memory_collection_repository.dart';
import 'package:notebook/src/data/in_memory_journal_repository.dart';
import 'package:notebook/src/data/in_memory_notebook_repository.dart';
import 'package:notebook/src/data/in_memory_trash_repository.dart';
import 'package:notebook_core/notebook_core.dart';

/// The same rules as the database's trash, in `notebook_storage`.
void main() {
  late InMemoryNotebookRepository notebooks;
  late InMemoryJournalRepository journal;
  late InMemoryTrashRepository trash;

  setUp(() {
    notebooks = InMemoryNotebookRepository();
    journal = InMemoryJournalRepository();
    trash = InMemoryTrashRepository(
      notebooks,
      journal,
      InMemoryCollectionRepository(notebooks, journal),
    );
  });

  Future<List<String>> titles({bool onlyUnfiled = false}) async => [
    for (final entry in await journal.page(
      limit: 100,
      onlyUnfiled: onlyUnfiled,
    ))
      entry.title,
  ];

  test('PN-HIS-010 an entry in the trash is hidden until restored', () async {
    final entry = JournalEntry.create(title: 'Gone');
    await journal.save(entry);
    await trash.trashEntry(entry.id);
    expect(await titles(), isEmpty);
    expect(await journal.find(entry.id), isNull);
    expect((await trash.list()).single.entry!.title, 'Gone');
    await trash.restore(entry.id);
    expect(await titles(), ['Gone']);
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
      expect(await titles(onlyUnfiled: true), ['Kept']);
      final [item] = await trash.list();
      expect(item.entryCount, 1);
    });

    test('comes back with them', () async {
      await trash.restore(travel.id);
      expect(await titles(onlyUnfiled: true), isEmpty);
      expect(await titles(), unorderedEquals(['Kept', 'Chosen']));
    });

    test('deleted forever, leaves the others in no notebook', () async {
      await trash.deleteForever(travel.id);
      expect(await titles(), ['Kept']);
      expect((await journal.find(kept.id))!.notebookId, isNull);
      expect(await notebooks.find(travel.id, includeTrashed: true), isNull);
      expect(await trash.list(), isEmpty);
    });
  });

  test('PN-TBD-011 the reminder waits three weeks', () async {
    final start = DateTime.now();
    final entry = JournalEntry.create(title: 'Gone');
    await journal.save(entry);
    await trash.trashEntry(entry.id, now: start);
    expect(
      await trash.isReminderDue(start.add(const Duration(days: 20))),
      isFalse,
    );
    expect(
      await trash.isReminderDue(start.add(const Duration(days: 21))),
      isTrue,
    );
    await trash.empty();
    expect(
      await trash.isReminderDue(start.add(const Duration(days: 99))),
      isFalse,
    );
  });
}
