import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/dashboard/notebook_card.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/data/in_memory_journal_repository.dart';
import 'package:notebook/src/journal/entry_card.dart';
import 'package:notebook/src/journal/page_draft.dart';
import 'package:notebook/src/journal/entry_list_controller.dart';
import 'package:notebook_core/notebook_core.dart';
import 'package:notebook_storage/notebook_storage.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> openJournal(WidgetTester tester) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tapText(tester, 'Journal');
  }

  // The test window is too narrow for tools beside the page.
  Future<void> openTools(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
  }

  Future<void> closeTools(WidgetTester tester) async {
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
  }

  Finder field(String hint) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.hintText == hint,
  );

  Future<void> write(WidgetTester tester, {String? title, String? text}) async {
    if (title != null) {
      await tester.enterText(field('Title (optional)'), title);
    }
    if (text != null) await tester.enterText(field('Write here...'), text);
    await tester.pump();
  }

  Future<List<JournalEntry>> saved() => data.journal.page(limit: 100);

  testWidgets('AT-001 PN-JRN-002 write two entries on the same day', (
    tester,
  ) async {
    await openJournal(tester);
    for (final text in ['Coffee with Sam', 'Long walk']) {
      await tapText(tester, 'New entry');
      await write(tester, text: text);
      await tapText(tester, 'Done');
    }

    expect(find.byType(EntryCard), findsNWidgets(2));
    expect(find.text('Today'), findsOneWidget, reason: 'one heading per day');
    final entries = await saved();
    expect(entries.map((e) => e.date).toSet(), {
      JournalDate.fromDateTime(DateTime.now()),
    });
  });

  testWidgets('PN-JRN-009 each day gets its own heading', (tester) async {
    await data.saveEntry(
      JournalEntry.create(title: 'Older', date: JournalDate(2026, 3, 4)),
    );
    await data.saveEntry(
      JournalEntry.create(title: 'Newer', date: JournalDate(2026, 3, 5)),
    );
    await openJournal(tester);
    final newer = tester.getTopLeft(find.text('Thursday, March 5, 2026')).dy;
    final older = tester.getTopLeft(find.text('Wednesday, March 4, 2026')).dy;
    expect(newer, lessThan(older));
  });

  group('PN-GEN-010 Ctrl+Enter', () {
    Future<void> pressCtrlEnter(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    testWidgets('saves while writing, without adding a line', (tester) async {
      await openJournal(tester);
      await tapText(tester, 'New entry');
      await write(tester, text: 'Long walk');
      await pressCtrlEnter(tester);
      expect((await saved()).single.text, 'Long walk');
      expect(find.text('My journal'), findsOneWidget);
    });

    testWidgets('saves when no text box is in use', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await data.saveEntry(JournalEntry.create(title: 'Trip'));
      await openJournal(tester);
      await tapText(tester, 'Trip');
      await tester.tap(find.byTooltip('Great'));
      await tester.pump();
      await pressCtrlEnter(tester);
      expect((await saved()).single.mood, Mood.great);
    });
  });

  testWidgets('a blank entry is not saved', (tester) async {
    await openJournal(tester);
    await tapText(tester, 'New entry');
    await write(tester, text: '   ');
    await tester.pump(PageDraft.saveDelay);
    await tapText(tester, 'Done');
    expect(find.text('My journal'), findsOneWidget);
    expect(await saved(), isEmpty);
    expect(find.textContaining('Not saved'), findsOneWidget);
  });

  group('PN-HIS-003 writing saves itself', () {
    testWidgets('while typing, without waiting for a pause', (tester) async {
      await openJournal(tester);
      await tapText(tester, 'New entry');
      for (var words = 1; words <= 4; words++) {
        await write(tester, text: 'word ' * words);
        await tester.pump(PageDraft.saveDelay ~/ 3);
      }
      final entry = (await saved()).single;
      expect(entry.text, startsWith('word word'));

      await tester.pump(PageDraft.saveDelay);
      final later = (await saved()).single;
      expect(later.id, entry.id, reason: 'still one entry');
      expect(later.text, 'word ' * 4);
      await tester.pump();
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('when going back', (tester) async {
      await openJournal(tester);
      await tapText(tester, 'New entry');
      await write(tester, text: 'Precious');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('My journal'), findsOneWidget);
      expect((await saved()).single.text, 'Precious');
    });

    testWidgets('when the app closes or goes to the background', (
      tester,
    ) async {
      await openJournal(tester);
      await tapText(tester, 'New entry');
      await write(tester, text: 'First');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect((await saved()).single.text, 'First');

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await write(tester, text: 'Second');
      await tester.binding.handleRequestAppExit();
      expect((await saved()).single.text, 'Second');
    });

    testWidgets('but an emptied entry keeps its last version', (tester) async {
      await data.saveEntry(JournalEntry.create(text: 'Precious'));
      await openJournal(tester);
      await tapText(tester, 'Precious');
      await write(tester, text: '');
      await tapText(tester, 'Done');
      expect((await saved()).single.text, 'Precious');
      expect(find.textContaining("can't be empty"), findsOneWidget);
    });

    testWidgets('and if saving fails, nothing is lost quietly', (tester) async {
      final journal = _FullDisk();
      data = AppData(
        notebooks: data.notebooks,
        journal: journal,
        documents: data.documents,
        tags: data.tags,
        collections: data.collections,
        trash: data.trash,
        pages: data.pages,
        templates: data.templates,
        keepsNotes: true,
      );
      await openJournal(tester);
      await tapText(tester, 'New entry');
      await write(tester, text: 'Precious');
      await tester.pump(PageDraft.saveDelay);
      await tester.pump();
      expect(find.text('Not saved'), findsOneWidget);

      await tapText(tester, 'Done');
      await tapText(tester, 'Keep writing');
      expect(find.text('Precious'), findsOneWidget);

      journal.isFull = false;
      await tapText(tester, 'Done');
      expect(find.text('My journal'), findsOneWidget);
      expect((await saved()).single.text, 'Precious');
    });
  });

  testWidgets('PN-DAT-001 PN-JRN-005 editing keeps id and creation time', (
    tester,
  ) async {
    final entry = JournalEntry.create(
      title: 'Trip',
      date: JournalDate(2026, 3, 4),
      now: DateTime.utc(2026, 5),
    );
    await data.saveEntry(entry);
    await openJournal(tester);
    await tapText(tester, 'Trip');

    await openTools(tester);
    await tapText(tester, 'Wednesday, March 4, 2026');
    await tapText(tester, '20');
    await tapText(tester, 'OK');
    await closeTools(tester);
    await write(tester, title: 'Road trip');
    await tapText(tester, 'Done');

    final changed = (await saved()).single;
    expect(changed.id, entry.id);
    expect(changed.createdAt, entry.createdAt);
    expect(changed.title, 'Road trip');
    expect(changed.date, JournalDate(2026, 3, 20));
    expect(find.text('Friday, March 20, 2026'), findsOneWidget);
  });

  testWidgets('PN-JRN-006 PN-JRN-013 file an entry in a notebook', (
    tester,
  ) async {
    final travel = Notebook.create(name: 'Travel');
    final entry = JournalEntry.create(title: 'Lisbon');
    await data.saveNotebook(travel);
    await data.saveEntry(entry);
    await openJournal(tester);

    await tapText(tester, 'Lisbon');
    await openTools(tester);
    await tapText(tester, 'No notebook');
    await tapText(tester, 'Travel');
    await closeTools(tester);
    await tapText(tester, 'Done');

    final moved = (await saved()).single;
    expect(moved.notebookId, travel.id);
    expect(moved.id, entry.id);
    expect(find.text('Put in "Travel"'), findsOneWidget);
    expect(find.byType(EntryCard), findsNothing, reason: 'it was filed');

    await tapText(tester, 'All entries');
    expect(
      find.descendant(
        of: find.byType(EntryCard),
        matching: find.text('Travel'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('PN-JRN-010 the journal shows filed entries only if asked', (
    tester,
  ) async {
    final travel = Notebook.create(name: 'Travel');
    await data.saveNotebook(travel);
    await data.saveEntry(
      JournalEntry.create(title: 'Lisbon', notebookId: travel.id),
    );
    await data.saveEntry(JournalEntry.create(title: 'Unfiled'));
    await openJournal(tester);
    expect(find.text('Unfiled'), findsOneWidget);
    expect(find.text('Lisbon'), findsNothing);

    await tapText(tester, 'All entries');
    expect(find.text('Unfiled'), findsOneWidget);
    expect(find.text('Lisbon'), findsOneWidget);

    await tapText(tester, 'All entries');
    expect(find.text('Lisbon'), findsNothing);
  });

  group('tools beside the page', () {
    final upTo = field('💻 Coding, ☕ coffee...');

    void useSize(WidgetTester tester, Size size) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    Future<void> addTag(WidgetTester tester, String name) async {
      await tester.enterText(field('Add a tag'), name);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    for (final (name, size) in [
      ('desktop', const Size(1280, 720)),
      ('phone', const Size(400, 800)),
    ]) {
      testWidgets(
        'PN-JRN-012 PN-JRN-015 PN-DAT-011 mood, up to and tags on a $name',
        (tester) async {
          useSize(tester, size);
          final isPhone = name == 'phone';
          await openJournal(tester);
          await tapText(tester, 'New entry');
          await write(tester, text: 'Learned about widgets');
          if (isPhone) await openTools(tester);
          expect(find.text('3 words'), findsOneWidget);
          await tester.tap(find.byTooltip('Good'));
          await tester.enterText(upTo, '💻 Coding, ☕ coffee');
          await addTag(tester, '#programming, life');
          await addTag(tester, 'Life');
          if (isPhone) await closeTools(tester);
          await tapText(tester, 'Done');

          final entry = (await saved()).single;
          expect(entry.mood, Mood.good);
          expect(entry.upTo, '💻 Coding, ☕ coffee');
          expect(find.text('💻 Coding, ☕ coffee'), findsOneWidget);
          final tags = await data.tags.list();
          expect(tags.map((tag) => tag.name), ['life', 'programming']);
          expect(entry.tagIds, tags.map((tag) => tag.id).toSet());
          expect(find.text('#programming'), findsOneWidget);
          expect(find.text('🙂 Good'), findsOneWidget);
        },
      );
    }

    testWidgets('a tag used before is offered again', (tester) async {
      useSize(tester, const Size(1280, 720));
      final life = Tag.create('life');
      await data.tags.save(life);
      await data.saveEntry(JournalEntry.create(title: 'Trip'));
      await openJournal(tester);
      await tapText(tester, 'Trip');
      await tester.tap(find.widgetWithText(ActionChip, 'life'));
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsNothing);
      await tapText(tester, 'Done');
      expect((await saved()).single.tagIds, {life.id});
    });

    testWidgets('mood and tags can be removed', (tester) async {
      useSize(tester, const Size(1280, 720));
      final life = Tag.create('life');
      await data.saveEntry(
        JournalEntry.create(title: 'Trip')
            .withMood(Mood.low)
            .withTags([life.id]),
        tags: [life],
      );
      await openJournal(tester);
      await tapText(tester, 'Trip');
      await tester.tap(find.byTooltip('Low'));
      await tester.tap(find.byTooltip('Remove life'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Done');
      final entry = (await saved()).single;
      expect(entry.mood, isNull);
      expect(entry.tagIds, isEmpty);
    });

    testWidgets('PN-UI-006 put an entry in collections from its page', (
      tester,
    ) async {
      useSize(tester, const Size(1280, 720));
      final trips = Collection.create(name: 'Trips');
      await data.saveCollection(trips);
      await openJournal(tester);
      await tapText(tester, 'New entry');
      await write(tester, text: 'Lisbon');

      Future<void> choose(String button, List<String> taps) async {
        await tester.ensureVisible(find.text(button));
        await tester.pumpAndSettle();
        await tapText(tester, button);
        for (final text in taps) {
          await tapText(tester, text);
        }
        await tapText(tester, 'Save');
      }

      // A new collection can be made in the same window, and is ticked.
      await tester.ensureVisible(find.text('Add to collections'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Add to collections');
      await tapText(tester, 'Trips');
      await tapText(tester, 'New collection');
      await tester.enterText(find.byType(TextField).last, 'Portugal');
      await tester.pump();
      await tapText(tester, 'Create');
      await tapText(tester, 'Save');
      expect(find.widgetWithText(Chip, 'Portugal'), findsOneWidget);
      await tapText(tester, 'Done');

      final entry = (await saved()).single;
      final portugal = (await data.collections.list()).firstWhere(
        (c) => c.name == 'Portugal',
      );
      expect(await data.collections.collectionsOf(entry.id), {
        trips.id,
        portugal.id,
      });

      // Taking it out of one again.
      await tapText(tester, 'Lisbon');
      await choose('Change collections', ['Trips']);
      await tapText(tester, 'Done');
      expect(await data.collections.collectionsOf(entry.id), {portugal.id});
    });

    testWidgets('a new tag is not kept if the entry is not saved', (
      tester,
    ) async {
      useSize(tester, const Size(1280, 720));
      await openJournal(tester);
      await tapText(tester, 'New entry');
      await addTag(tester, 'life');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(await data.tags.list(), isEmpty);
    });

    testWidgets('opening and resizing an entry changes nothing', (
      tester,
    ) async {
      useSize(tester, const Size(1280, 720));
      final tags = [Tag.create('life'), Tag.create('travel')];
      await data.saveEntry(
        JournalEntry.create(title: 'Trip').withTags([tags.first.id]),
        tags: tags,
      );
      await openJournal(tester);
      await tapText(tester, 'Trip');
      for (final width in [500.0, 1280.0, 500.0]) {
        tester.view.physicalSize = Size(width, 720);
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('#life'), findsOneWidget);
      expect(find.textContaining('#travel'), findsNothing);
      // It would say so if it had anything to save.
      expect(find.text('Saved'), findsOneWidget);
    });

    testWidgets('PN-PLT-008 resizing the window keeps the writing', (
      tester,
    ) async {
      useSize(tester, const Size(1280, 720));
      await openJournal(tester);
      await tapText(tester, 'New entry');
      await write(tester, text: 'Still here');
      tester.view.physicalSize = const Size(500, 720);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.tune), findsOneWidget);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(find.text('Still here'), findsOneWidget);
    });
  });

  testWidgets('a notebook shows only its own entries, and adds to itself', (
    tester,
  ) async {
    final travel = Notebook.create(name: 'Travel');
    await data.saveNotebook(travel);
    await data.saveEntry(
      JournalEntry.create(title: 'Lisbon', notebookId: travel.id),
    );
    await data.saveEntry(JournalEntry.create(title: 'Unfiled'));
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();

    // The shelves above can push the notebook cards off a small screen.
    final card = find.widgetWithText(NotebookCard, 'Travel');
    await tester.scrollUntilVisible(
      card,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text('Lisbon'), findsOneWidget);
    expect(find.text('Unfiled'), findsNothing);

    await tapText(tester, 'New entry');
    await write(tester, title: 'Porto');
    await tapText(tester, 'Done');
    expect(find.text('Porto'), findsOneWidget);
    final inTravel = await data.journal.page(limit: 9, notebookId: travel.id);
    expect(inTravel, hasLength(2));
  });

  testWidgets('an entry stays in its archived notebook when edited', (
    tester,
  ) async {
    final old = Notebook.create(name: 'Old').archive();
    await data.saveNotebook(old);
    await data.saveEntry(
      JournalEntry.create(title: 'Memory', notebookId: old.id),
    );
    await openJournal(tester);
    await tapText(tester, 'All entries');
    await tapText(tester, 'Memory');
    await openTools(tester);
    expect(find.text('Old (archived)'), findsOneWidget);
    await closeTools(tester);
    await write(tester, title: 'Memories');
    await tapText(tester, 'Done');
    expect((await saved()).single.notebookId, old.id);
  });

  test('PN-PER-009 entries load a page at a time', () async {
    const count = EntryListController.pageSize + 5;
    for (var i = 0; i < count; i++) {
      await data.saveEntry(JournalEntry.create(title: '$i'));
    }
    final list = EntryListController(data);
    addTearDown(list.dispose);
    await list.reload();
    expect(list.entries, hasLength(EntryListController.pageSize));
    await list.loadMore();
    expect(list.entries.map((e) => e.id).toSet(), hasLength(count));
    await list.loadMore();
    expect(list.entries, hasLength(count));
  });

  testWidgets('PN-PER-004 a list that cannot be seen waits to refresh', (
    tester,
  ) async {
    final data = emptyData();
    final list = EntryListController(data);
    addTearDown(list.dispose);
    await list.reload();

    // As when the list is behind the page of an entry being written.
    list.isHidden = true;
    await data.saveEntry(JournalEntry.create(title: 'New'));
    await tester.pump();
    expect(list.entries, isEmpty);

    list.isHidden = false;
    await tester.pump();
    expect(list.entries.single.title, 'New');
  });

  testWidgets('PN-PLT-008 writing fits a phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    // The test fails by itself if anything overflows.
    await data.saveNotebook(Notebook.create(name: 'A long name ' * 8));
    await data.saveEntry(
      JournalEntry.create(title: 'Title ' * 30, text: 'Words ' * 200),
    );
    await openJournal(tester);
    await tester.ensureVisible(find.text('New entry'));
    await tester.pumpAndSettle();
    await tapText(tester, 'New entry');
    await write(tester, title: 'Hello ' * 10, text: 'Words ' * 200);
    expect(find.text('Done'), findsOneWidget);
    await tester.ensureVisible(find.byIcon(Icons.tune));
    await tester.pumpAndSettle();
    await openTools(tester);
    expect(find.text('Mood'), findsOneWidget);
  });
}

/// A journal that can't save until there is room on the disk.
final class _FullDisk extends InMemoryJournalRepository {
  bool isFull = true;

  @override
  Future<void> save(JournalEntry entry) async {
    if (isFull) throw const StorageException(13);
    await super.save(entry);
  }
}
