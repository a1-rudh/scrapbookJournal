import 'package:flutter_test/flutter_test.dart';
import 'package:notebook/src/data/in_memory_collection_repository.dart';
import 'package:notebook/src/data/in_memory_document_repository.dart';
import 'package:notebook/src/data/in_memory_journal_repository.dart';
import 'package:notebook/src/data/in_memory_notebook_repository.dart';
import 'package:notebook/src/data/in_memory_template_repository.dart';
import 'package:notebook/src/data/in_memory_trash_repository.dart';
import 'package:notebook_core/notebook_core.dart';

/// The same rules as the database's collections, in `notebook_storage`.
void main() {
  late InMemoryNotebookRepository notebooks;
  late InMemoryJournalRepository journal;
  late InMemoryCollectionRepository collections;
  late InMemoryTrashRepository trash;
  late Collection calculus;
  late Collection trips;
  late Notebook notes;
  late JournalEntry idea;

  setUp(() async {
    notebooks = InMemoryNotebookRepository();
    journal = InMemoryJournalRepository();
    collections = InMemoryCollectionRepository(notebooks, journal);
    trash = InMemoryTrashRepository(
      notebooks,
      journal,
      InMemoryDocumentRepository(),
      collections,
      InMemoryTemplateRepository(),
    );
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

  Future<List<String>> loose() async => [
    for (final entry in await journal.page(
      limit: 100,
      onlyUnfiled: true,
      outsideCollections: true,
    ))
      entry.title,
  ];

  group('PN-UI-006 PN-DAT-008 a collection', () {
    test('holds notebooks and entries, each in several collections', () async {
      await collections.setCollectionsOf(notes.id, {calculus.id, trips.id});
      await collections.setCollectionsOf(idea.id, {calculus.id});
      expect(
        [for (final c in await collections.list()) c.name],
        ['Calculus', 'Trips'],
      );
      expect((await collections.notebooksIn(trips.id)).single.id, notes.id);
      expect((await collections.entriesIn(calculus.id)).single.id, idea.id);
      expect(await collections.filed(), {notes.id, idea.id});
      expect(await loose(), ['Loose']);
    });

    test('PN-DAT-010 in the trash, lets go of what it holds', () async {
      await collections.setCollectionsOf(idea.id, {calculus.id});
      await trash.trashCollection(calculus.id);
      expect(await collections.filed(), isEmpty);
      expect(await loose(), unorderedEquals(['Idea', 'Loose']));
      expect((await trash.list()).single.collection!.name, 'Calculus');

      await collections.setCollectionsOf(idea.id, {trips.id});
      await trash.restore(calculus.id);
      expect(await collections.collectionsOf(idea.id), {calculus.id, trips.id});
    });

    test('PN-DAT-010 deleted forever, deletes nothing it held', () async {
      await collections.setCollectionsOf(notes.id, {calculus.id});
      await trash.trashCollection(calculus.id);
      await trash.deleteForever(calculus.id);
      expect(await trash.list(), isEmpty);
      expect((await notebooks.list()).single.id, notes.id);
    });

    test('drops what is deleted for good', () async {
      await collections.setCollectionsOf(idea.id, {calculus.id});
      await trash.trashEntry(idea.id);
      expect(await collections.entriesIn(calculus.id), isEmpty);
      await trash.deleteForever(idea.id);
      expect(await collections.filed(), isEmpty);
    });

    test('is recent when opened', () async {
      await collections.markOpened(trips.id, DateTime.utc(2100));
      expect(
        [for (final c in await collections.recent()) c.name],
        ['Trips', 'Calculus'],
      );
    });
  });
}
