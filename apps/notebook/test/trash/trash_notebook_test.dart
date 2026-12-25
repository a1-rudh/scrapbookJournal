import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/dashboard/notebook_card.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;
  late Notebook trip;

  setUp(() async {
    data = emptyData();
    trip = Notebook.create(name: 'Trip');
    await data.saveNotebook(trip);
  });

  Future<void> addEntries(List<String> titles) async {
    for (final title in titles) {
      await data.saveEntry(
        JournalEntry.create(title: title, notebookId: trip.id),
      );
    }
  }

  Future<void> askToTrash(WidgetTester tester) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Options for Trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to trash'));
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
  }

  Future<void> tick(WidgetTester tester, String text) async {
    await tester.tap(find.widgetWithText(CheckboxListTile, text));
    await tester.pumpAndSettle();
  }

  Future<List<String>> titles({
    EntityId? notebookId,
    bool unfiled = false,
  }) async => [
    for (final entry in await data.journal.page(
      limit: 100,
      notebookId: notebookId,
      onlyUnfiled: unfiled,
    ))
      entry.title,
  ];

  group('PN-DAT-009 a notebook', () {
    testWidgets('with no entries goes to the trash after a simple question', (
      tester,
    ) async {
      await askToTrash(tester);
      expect(find.text('Delete "Trip"?'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);

      await confirm(tester);
      expect(find.byType(NotebookCard), findsNothing);
      expect(find.text('"Trip" moved to the trash'), findsOneWidget);
      expect(find.text('Trash (1)'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.byType(NotebookCard), findsOneWidget);
    });

    testWidgets('stays when the question is cancelled', (tester) async {
      await addEntries(['Day 1']);
      await askToTrash(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(NotebookCard), findsOneWidget);
      expect(await data.trash.list(), isEmpty);
    });

    testWidgets('PN-DAT-037 takes only the ticked entries with it', (
      tester,
    ) async {
      await addEntries(['Day 1', 'Day 2', 'Day 3']);
      await askToTrash(tester);
      expect(find.text('Select all (3)'), findsOneWidget);
      expect(find.text('Move to trash'), findsOneWidget);

      await tick(tester, 'Day 2');
      expect(find.text('Move to trash with 1 entry'), findsOneWidget);
      await confirm(tester);

      expect(find.byType(NotebookCard), findsNothing);
      expect(await titles(unfiled: true), unorderedEquals(['Day 1', 'Day 3']));
      final [item] = await data.trash.list();
      expect(item.notebook!.name, 'Trip');
      expect(item.entryCount, 1);
    });

    testWidgets('PN-DAT-037 select all ticks every entry, and again none', (
      tester,
    ) async {
      await addEntries(['Day 1', 'Day 2']);
      await askToTrash(tester);
      await tick(tester, 'Select all (2)');
      expect(find.text('Move to trash with 2 entries'), findsOneWidget);
      await tick(tester, 'Select all (2)');
      expect(find.text('Move to trash'), findsOneWidget);

      await tick(tester, 'Day 1');
      await tick(tester, 'Select all (2)');
      expect(find.text('Move to trash with 2 entries'), findsOneWidget);
      await confirm(tester);
      expect(await titles(unfiled: true), isEmpty);
    });

    testWidgets('comes back from the trash with all its entries', (
      tester,
    ) async {
      await addEntries(['Day 1', 'Day 2']);
      await askToTrash(tester);
      await tick(tester, 'Day 1');
      await confirm(tester);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.byType(NotebookCard), findsOneWidget);
      expect(
        await titles(notebookId: trip.id),
        unorderedEquals(['Day 1', 'Day 2']),
      );
      expect(await titles(unfiled: true), isEmpty);
    });
  });

  testWidgets('PN-PLT-008 the question fits a phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await addEntries([for (var day = 1; day <= 20; day++) 'Day $day']);
    // The test fails by itself if anything overflows.
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Options for Trip'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Options for Trip'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to trash'));
    await tester.pumpAndSettle();
    // The question scrolls; Select all starts below the fold at this size.
    await tester.ensureVisible(find.text('Select all (20)'));
    await tester.pumpAndSettle();
    await tick(tester, 'Select all (20)');
    expect(find.text('Move to trash with 20 entries'), findsOneWidget);
  });
}
