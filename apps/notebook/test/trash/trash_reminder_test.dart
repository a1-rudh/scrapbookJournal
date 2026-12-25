import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  /// Puts two entries in the trash, [daysAgo] days ago.
  Future<void> trashTwo({required int daysAgo}) async {
    final when = DateTime.now().subtract(Duration(days: daysAgo));
    for (final title in ['One', 'Two']) {
      final entry = JournalEntry.create(title: title);
      await data.saveEntry(entry);
      await data.trash.trashEntry(entry.id, now: when);
    }
  }

  Future<void> start(WidgetTester tester) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
  }

  const reminder = 'You have 2 things in the trash.';

  group('PN-TBD-011 the reminder to empty the trash', () {
    testWidgets('waits three weeks', (tester) async {
      await trashTwo(daysAgo: 20);
      await start(tester);
      expect(find.text(reminder), findsNothing);
    });

    testWidgets('shows after three weeks, and Not now hides it', (
      tester,
    ) async {
      await trashTwo(daysAgo: 22);
      await start(tester);
      expect(find.text(reminder), findsOneWidget);

      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.text(reminder), findsNothing);
      expect(await data.trash.list(), hasLength(2));
      expect(await data.trash.isReminderDue(), isFalse);
      expect(
        await data.trash.isReminderDue(
          DateTime.now().add(const Duration(days: 22)),
        ),
        isTrue,
      );
    });

    testWidgets('empties the trash only after asking', (tester) async {
      await trashTwo(daysAgo: 22);
      await start(tester);
      await tester.tap(find.text('Empty trash'));
      await tester.pumpAndSettle();
      expect(find.text('Empty the trash?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await data.trash.list(), hasLength(2));

      await tester.tap(find.text('Empty trash'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Empty trash'));
      await tester.pumpAndSettle();
      expect(find.text(reminder), findsNothing);
      expect(find.text('Trash (0)'), findsOneWidget);
      expect(await data.trash.list(), isEmpty);
    });
  });
}
