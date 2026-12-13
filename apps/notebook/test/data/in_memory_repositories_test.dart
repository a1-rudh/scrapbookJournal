import 'package:flutter_test/flutter_test.dart';
import 'package:notebook/src/data/in_memory_journal_repository.dart';
import 'package:notebook/src/data/in_memory_notebook_repository.dart';
import 'package:notebook_core/notebook_core.dart';

void main() {
  group('notebooks', () {
    test('saving a changed notebook replaces the old one', () async {
      final store = InMemoryNotebookRepository();
      final notebook = Notebook.create(name: 'Travel');
      await store.save(notebook);
      await store.save(notebook.rename('Trips'));

      expect((await store.list()).single.name, 'Trips');
      expect((await store.find(notebook.id))?.name, 'Trips');
      expect(await store.find(EntityId.generate()), isNull);
    });

    test('archived notebooks are listed separately', () async {
      final store = InMemoryNotebookRepository();
      await store.save(Notebook.create(name: 'Active'));
      await store.save(Notebook.create(name: 'Old').archive());

      expect((await store.list()).single.name, 'Active');
      expect((await store.list(archived: true)).single.name, 'Old');
    });
  });

  group('journal entries', () {
    test('PN-PER-009 pages cover every entry once, newest first', () async {
      final store = InMemoryJournalRepository();
      // Two entries per day, so a page can end in the middle of a day.
      for (var i = 0; i < 10; i++) {
        await store.save(
          JournalEntry.create(
            title: '$i',
            date: JournalDate(2026, 1, 1 + i ~/ 2),
            now: DateTime.utc(2026, 2, 1, i),
          ),
        );
      }

      final titles = <String>[];
      JournalEntry? last;
      while (true) {
        final page = await store.page(limit: 3, after: last);
        if (page.isEmpty) break;
        expect(page.length, lessThanOrEqualTo(3));
        titles.addAll(page.map((entry) => entry.title));
        last = page.last;
      }
      expect(titles, [for (var i = 9; i >= 0; i--) '$i']);
    });

    test('PN-DAT-006 entries in no notebook can be listed alone', () async {
      final store = InMemoryJournalRepository();
      final loose = JournalEntry.create(text: 'Loose');
      await store.save(loose);
      await store.save(
        JournalEntry.create(text: 'Filed', notebookId: EntityId.generate()),
      );
      final page = await store.page(limit: 10, onlyUnfiled: true);
      expect(page.single.id, loose.id);
    });

    test('PN-JRN-013 a moved entry appears only in its new notebook', () async {
      final store = InMemoryJournalRepository();
      final from = EntityId.generate();
      final to = EntityId.generate();
      final entry = JournalEntry.create(text: 'Hello', notebookId: from);
      await store.save(entry);
      await store.save(entry.moveTo(to));

      expect(await store.page(limit: 10, notebookId: from), isEmpty);
      final moved = await store.page(limit: 10, notebookId: to);
      expect(moved.single.id, entry.id);
      expect(await store.page(limit: 10), hasLength(1));
    });
  });
}
