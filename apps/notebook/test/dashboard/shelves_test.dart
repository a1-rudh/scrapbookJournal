import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/collections/collection_page.dart';
import 'package:notebook/src/collections/collections_page.dart';
import 'package:notebook/src/dashboard/notebook_card.dart';
import 'package:notebook/src/dashboard/shelves.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/documents/document_shelf.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  /// Opens the home page in a window tall enough for every shelf, as only
  /// what is in view is built.
  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(800, 1000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String name, String action) async {
    await tester.ensureVisible(find.byTooltip('Options for $name'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Options for $name'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  List<String> cardNames(WidgetTester tester, {Finder? within}) => [
    for (final card in tester.widgetList<NotebookCard>(
      within == null
          ? find.byType(NotebookCard)
          : find.descendant(of: within, matching: find.byType(NotebookCard)),
    ))
      card.notebook.name,
  ];

  List<String> entryTitles(WidgetTester tester) => [
    for (final tile in tester.widgetList<EntryTile>(find.byType(EntryTile)))
      tile.entry.title,
  ];

  /// Three notebooks, shown newest first: C, B, A.
  Future<List<Notebook>> threeNotebooks() async {
    final notebooks = [
      for (final (index, name) in ['A', 'B', 'C'].indexed)
        Notebook.create(name: name, now: DateTime.utc(2026, index + 1)),
    ];
    for (final notebook in notebooks) {
      await data.saveNotebook(notebook);
    }
    return notebooks;
  }

  Future<List<String>> savedOrder() async {
    final active =
        (await data.notebooks.list()).where((n) => !n.isArchived).toList()
          ..sort(Notebook.compareForDashboard);
    return [for (final n in active) n.name];
  }

  group('PN-UI-001 the journal shelf', () {
    testWidgets('shows entries in no notebook and no collection', (
      tester,
    ) async {
      final travel = Notebook.create(name: 'Travel');
      await data.saveNotebook(travel);
      final ideas = Collection.create(name: 'Ideas');
      await data.saveCollection(ideas);
      await data.saveEntry(JournalEntry.create(title: 'Loose'));
      await data.saveEntry(
        JournalEntry.create(title: 'Filed', notebookId: travel.id),
      );
      final collected = JournalEntry.create(title: 'Collected');
      await data.saveEntry(collected);
      await data.setCollectionsOf(collected.id, {ideas.id});
      await open(tester);

      expect(entryTitles(tester), ['Loose']);
    });

    testWidgets('keeps the newest ten, and See all opens the Journal', (
      tester,
    ) async {
      for (var day = 1; day <= 12; day++) {
        await data.saveEntry(
          JournalEntry.create(
            title: 'Day $day',
            date: JournalDate(2026, 3, day),
          ),
        );
      }
      await open(tester);
      final titles = entryTitles(tester);
      expect(titles, hasLength(10));
      expect(titles.first, 'Day 12');

      await tester.tap(find.text('See all').first);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<NavigationRail>(find.byType(NavigationRail))
            .selectedIndex,
        1,
      );
    });

    testWidgets('is hidden when there are no loose entries', (tester) async {
      await open(tester);
      expect(find.text('Journal entries'), findsNothing);
    });
  });

  group('PN-UI-001 PN-UI-006 collections', () {
    testWidgets('a notebook in a collection leaves the shelf unless pinned', (
      tester,
    ) async {
      final [a, b, _] = await threeNotebooks();
      final trips = Collection.create(name: 'Trips');
      await data.saveCollection(trips);
      await data.setCollectionsOf(a.id, {trips.id});
      await data.setCollectionsOf(b.id, {trips.id});
      await data.saveNotebook(b.pin());
      await open(tester);

      expect(cardNames(tester), ['B', 'C'], reason: 'B is pinned');
      expect(find.widgetWithText(CollectionTile, 'Trips'), findsOneWidget);
    });

    testWidgets('New collection adds one to the shelf', (tester) async {
      await open(tester);
      await tester.tap(find.text('New collection'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Calculus');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Create'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(CollectionTile, 'Calculus'), findsOneWidget);
      expect((await data.collections.list()).single.name, 'Calculus');
    });

    testWidgets('a collection opens to show what is in it', (tester) async {
      final [a, _, _] = await threeNotebooks();
      final trips = Collection.create(name: 'Trips');
      await data.saveCollection(trips);
      await data.setCollectionsOf(a.id, {trips.id});
      final lisbon = JournalEntry.create(title: 'Lisbon');
      await data.saveEntry(lisbon);
      await data.setCollectionsOf(lisbon.id, {trips.id});
      await open(tester);

      await tester.tap(find.widgetWithText(CollectionTile, 'Trips'));
      await tester.pumpAndSettle();
      final page = find.byType(CollectionPage);
      expect(cardNames(tester, within: page), ['A']);
      expect(
        find.descendant(of: page, matching: find.text('Lisbon')),
        findsOneWidget,
      );
    });

    testWidgets('rename a collection, then move it to the trash', (
      tester,
    ) async {
      final [a, _, _] = await threeNotebooks();
      final trips = Collection.create(name: 'Trips');
      await data.saveCollection(trips);
      await data.setCollectionsOf(a.id, {trips.id});
      await open(tester);
      await tester.tap(find.widgetWithText(CollectionTile, 'Trips'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Options for this collection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Journeys');
      await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
      await tester.pumpAndSettle();
      expect((await data.collections.find(trips.id))?.name, 'Journeys');

      await tester.tap(find.byTooltip('Options for this collection'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to trash'));
      await tester.pumpAndSettle();

      expect(find.byType(CollectionPage), findsNothing);
      expect(find.text('"Journeys" moved to the trash'), findsOneWidget);
      expect(await data.collections.list(), isEmpty);
      expect(cardNames(tester), ['C', 'B', 'A'], reason: 'A is back');
      expect((await data.notebooks.find(a.id))?.isArchived, isFalse);
    });

    testWidgets('See all lists every collection', (tester) async {
      for (final name in ['Trips', 'Calculus']) {
        await data.saveCollection(Collection.create(name: name));
      }
      await open(tester);
      await tester.tap(find.text('See all'));
      await tester.pumpAndSettle();
      expect(find.text('All collections'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CollectionsPage),
          matching: find.byType(CollectionTile),
        ),
        findsNWidgets(2),
      );
    });
  });

  group('PN-UI-006 adding to collections', () {
    Future<void> tickAndSave(WidgetTester tester, List<String> names) async {
      for (final name in names) {
        await tester.tap(find.widgetWithText(CheckboxListTile, name));
        await tester.pump();
      }
      await tester.tap(find.widgetWithText(FilledButton, 'Save'));
      await tester.pumpAndSettle();
    }

    testWidgets('a notebook from its card, which then leaves the shelf', (
      tester,
    ) async {
      final [a, _, _] = await threeNotebooks();
      final trips = Collection.create(name: 'Trips');
      await data.saveCollection(trips);
      await open(tester);

      await choose(tester, 'A', 'Add to collections…');
      expect(find.text('Choose where "A" belongs.'), findsOneWidget);
      await tickAndSave(tester, ['Trips']);

      expect(await data.collections.collectionsOf(a.id), {trips.id});
      expect(cardNames(tester), ['C', 'B']);
    });

    testWidgets('cancelling changes nothing', (tester) async {
      final [a, _, _] = await threeNotebooks();
      await data.saveCollection(Collection.create(name: 'Trips'));
      await open(tester);
      await choose(tester, 'A', 'Add to collections…');
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Trips'));
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await data.collections.collectionsOf(a.id), isEmpty);
    });

    testWidgets('an entry from its tile, which then leaves the shelf', (
      tester,
    ) async {
      final trips = Collection.create(name: 'Trips');
      await data.saveCollection(trips);
      final lisbon = JournalEntry.create(title: 'Lisbon');
      await data.saveEntry(lisbon);
      await data.saveEntry(JournalEntry.create(title: 'Porto'));
      await open(tester);

      await tester.tap(find.byTooltip('Options for Lisbon'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to collections…'));
      await tester.pumpAndSettle();
      await tickAndSave(tester, ['Trips']);

      expect(await data.collections.collectionsOf(lisbon.id), {trips.id});
      expect(entryTitles(tester), ['Porto']);
    });

    testWidgets('an entry from its tile goes to the trash', (tester) async {
      await data.saveEntry(JournalEntry.create(title: 'Lisbon'));
      await open(tester);
      await tester.tap(find.byTooltip('Options for Lisbon'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to trash'));
      await tester.pumpAndSettle();
      expect(find.text('"Lisbon" moved to the trash'), findsOneWidget);
      expect(entryTitles(tester), isEmpty);
    });
  });

  group('PN-UI-004 moving cards', () {
    testWidgets('Move earlier and Move later', (tester) async {
      await threeNotebooks();
      await open(tester);
      expect(cardNames(tester), ['C', 'B', 'A']);

      await choose(tester, 'A', 'Move earlier');
      expect(cardNames(tester), ['C', 'A', 'B']);
      await choose(tester, 'C', 'Move later');
      expect(cardNames(tester), ['A', 'C', 'B']);
      expect(await savedOrder(), ['A', 'C', 'B'], reason: 'it is kept');

      // The first card can't move earlier.
      await tester.tap(find.byTooltip('Options for A'));
      await tester.pumpAndSettle();
      expect(find.text('Move earlier'), findsNothing);
      expect(find.text('Move later'), findsOneWidget);
    });

    testWidgets('drag a card onto another to take its place', (tester) async {
      await threeNotebooks();
      await open(tester);

      // In tests the app acts like a phone, so press and hold first.
      final gesture = await tester.startGesture(
        tester.getCenter(find.widgetWithText(NotebookCard, 'A')),
      );
      await tester.pump(const Duration(seconds: 1));
      await gesture.moveTo(
        tester.getCenter(find.widgetWithText(NotebookCard, 'C')),
      );
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(cardNames(tester), ['A', 'C', 'B']);
      expect(await savedOrder(), ['A', 'C', 'B']);
    });

    testWidgets('pinned cards stay first', (tester) async {
      final [a, _, _] = await threeNotebooks();
      await data.saveNotebook(a.pin());
      await open(tester);
      expect(cardNames(tester), ['A', 'C', 'B']);

      // B can't move ahead of the pinned card.
      await choose(tester, 'B', 'Move earlier');
      expect(cardNames(tester), ['A', 'B', 'C']);
      await tester.tap(find.byTooltip('Options for B'));
      await tester.pumpAndSettle();
      expect(find.text('Move earlier'), findsNothing);
    });
  });

  testWidgets('PN-PLT-008 the shelves fit a phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await data.saveEntry(
      JournalEntry.create(
        title: 'A very long title for an entry ' * 3,
        text: 'Some words ' * 40,
      ),
    );
    await data.saveCollection(
      Collection.create(name: 'A very long collection name ' * 3),
    );
    await data.createDocument('A very long name for a document ' * 3);
    await data.saveNotebook(Notebook.create(name: 'Travel'));
    // The test fails by itself if anything overflows.
    await open(tester, size: const Size(360, 640));
    // At this size the shelves start below the fold, so scroll to them.
    final page = find.byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    );
    for (final tile in [
      EntryTile,
      DocumentTile,
      CollectionTile,
      NotebookCard,
    ]) {
      await tester.scrollUntilVisible(
        find.byType(tile),
        100,
        scrollable: page.first,
      );
      expect(find.byType(tile), findsOneWidget);
    }
  });
}
