import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/entry_card.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
  }

  Future<void> openTrash(WidgetTester tester) async {
    await tapText(tester, 'Notebooks');
    await tester.tap(find.textContaining('Trash ('));
    await tester.pumpAndSettle();
  }

  Future<List<String>> journalTitles() async => [
    for (final entry in await data.journal.page(limit: 100)) entry.title,
  ];

  group('PN-UI-014 an entry', () {
    testWidgets('goes to the trash from its card, and Undo brings it back', (
      tester,
    ) async {
      await data.saveEntry(JournalEntry.create(title: 'Gone'));
      await data.saveEntry(JournalEntry.create(title: 'Kept'));
      await start(tester);
      await tapText(tester, 'Journal');

      await tester.tap(find.byTooltip('Options').first);
      await tester.pumpAndSettle();
      await tapText(tester, 'Move to trash');
      expect(find.byType(EntryCard), findsOneWidget);
      expect(find.text('"Kept" moved to the trash'), findsOneWidget);
      expect(await journalTitles(), ['Gone']);

      await tapText(tester, 'Undo');
      expect(find.byType(EntryCard), findsNWidgets(2));
    });

    testWidgets('goes to the trash from its page, with the latest writing', (
      tester,
    ) async {
      await data.saveEntry(JournalEntry.create(title: 'Gone', text: 'old'));
      await start(tester);
      await tapText(tester, 'Journal');
      await tapText(tester, 'Gone');
      await tester.enterText(find.text('old'), 'new');
      await tester.pump();

      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Move to trash');
      expect(find.byType(EntryCard), findsNothing);
      final [item] = await data.trash.list();
      expect(item.entry!.text, 'new');
    });
  });

  group('PN-HIS-010 the trash page', () {
    setUp(() async {
      final first = JournalEntry.create(title: 'First');
      final second = JournalEntry.create(title: 'Second');
      final kept = JournalEntry.create(title: 'Kept');
      for (final entry in [first, second, kept]) {
        await data.saveEntry(entry);
      }
      final now = DateTime.now();
      await data.trash.trashEntry(
        first.id,
        now: now.subtract(const Duration(hours: 1)),
      );
      await data.trash.trashEntry(second.id, now: now);
    });

    testWidgets('lists what is in the trash', (tester) async {
      await start(tester);
      expect(find.text('Trash (2)'), findsOneWidget);
      await openTrash(tester);
      expect(find.text('First'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
      expect(find.textContaining('Deleted '), findsNWidgets(2));
    });

    testWidgets('restores an entry', (tester) async {
      await start(tester);
      await openTrash(tester);
      await tester.tap(find.text('Restore').first);
      await tester.pumpAndSettle();
      expect(find.text('"Second" restored'), findsOneWidget);
      expect(await journalTitles(), containsAll(['Second', 'Kept']));
      expect(await data.trash.list(), hasLength(1));
    });

    testWidgets('PN-HIS-012 deletes forever only after asking', (tester) async {
      await start(tester);
      await openTrash(tester);
      await tester.tap(find.byTooltip('Delete forever').first);
      await tester.pumpAndSettle();
      expect(find.text('Delete "Second" forever?'), findsOneWidget);
      await tapText(tester, 'Cancel');
      expect(await data.trash.list(), hasLength(2));

      await tester.tap(find.byTooltip('Delete forever').first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete forever'));
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsNothing);
      expect(await data.trash.list(), hasLength(1));
    });

    testWidgets('empties the trash after asking', (tester) async {
      await start(tester);
      await openTrash(tester);
      await tapText(tester, 'Empty trash');
      expect(find.text('Empty the trash?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Empty trash'));
      await tester.pumpAndSettle();
      expect(find.text('The trash is empty'), findsOneWidget);
      expect(await journalTitles(), ['Kept']);
    });
  });
}
