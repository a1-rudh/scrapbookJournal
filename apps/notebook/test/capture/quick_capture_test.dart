import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  Future<void> openApp(WidgetTester tester) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<List<JournalEntry>> saved() => data.journal.page(limit: 100);
  final box = find.widgetWithText(AlertDialog, 'Quick capture');
  final field = find.descendant(of: box, matching: find.byType(TextField));

  for (final page in ['Notebooks', 'Journal']) {
    testWidgets('PN-UI-010 PN-UI-011 capture from $page, in no notebook', (
      tester,
    ) async {
      await openApp(tester);
      await tester.tap(find.text(page));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quick capture'));
      await tester.pumpAndSettle();
      await tester.enterText(field, 'Buy chestnuts');
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(box, findsNothing);
      expect(find.text('Saved as PostIt #1'), findsOneWidget);
      final entry = (await saved()).single;
      expect(entry.text, 'Buy chestnuts');
      expect(entry.notebookId, isNull);
      expect(entry.date, JournalDate.fromDateTime(DateTime.now()));
    });
  }

  testWidgets('PN-UI-016 captures are numbered until they get a title', (
    tester,
  ) async {
    await data.saveEntry(JournalEntry.create(text: 'Not a capture'));
    await data.capture('First');
    await data.capture('Second');
    await openApp(tester);
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Quick capture')), findsWidgets);
    expect(find.byIcon(Icons.bolt), findsNWidgets(3), reason: 'and the button');
    expect(find.text('PostIt #2'), findsOneWidget);

    await tester.tap(find.text('PostIt #1'));
    await tester.pumpAndSettle();
    final title = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.hintText == 'PostIt #1',
    );
    await tester.enterText(title, 'Shopping');
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping'), findsOneWidget);
    expect(find.text('PostIt #1'), findsNothing);
    expect(find.byIcon(Icons.bolt), findsNWidgets(3), reason: 'still a PostIt');
    expect((await data.capture('Third')).postItNumber, 3);
  });

  testWidgets('PN-GEN-010 the keyboard opens and saves a capture', (
    tester,
  ) async {
    await openApp(tester);
    await press(tester, LogicalKeyboardKey.keyN);
    await press(tester, LogicalKeyboardKey.keyN);
    expect(box, findsOneWidget, reason: 'only one box at a time');
    await tester.enterText(field, 'From the keyboard');
    await press(tester, LogicalKeyboardKey.enter);
    expect((await saved()).single.text, 'From the keyboard');
  });

  testWidgets(
    'the box mentions Ctrl+Enter only where there is a keyboard',
    (tester) async {
      await openApp(tester);
      await press(tester, LogicalKeyboardKey.keyN);
      expect(
        find.textContaining('Ctrl+Enter'),
        debugDefaultTargetPlatformOverride == TargetPlatform.windows
            ? findsOneWidget
            : findsNothing,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.windows,
      TargetPlatform.android,
    }),
  );

  testWidgets('PN-UI-010 capture works while writing an entry', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New entry'));
    await tester.pumpAndSettle();
    await press(tester, LogicalKeyboardKey.keyN);
    expect(box, findsOneWidget);
  });

  testWidgets('PN-HIS-003 a capture is kept if the app closes', (tester) async {
    await openApp(tester);
    Future<void> type(String text) async {
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), text);
    }

    await type('On the bus');
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect((await data.journal.page(limit: 9)).single.text, 'On the bus');

    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    await type('At my desk');
    await tester.binding.handleRequestAppExit();
    expect(await data.journal.page(limit: 9), hasLength(2));
  });

  testWidgets('cancelling asks first if something was written', (tester) async {
    await openApp(tester);
    await press(tester, LogicalKeyboardKey.keyN);
    await tester.enterText(field, 'Precious');
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep writing'));
    await tester.pumpAndSettle();
    expect(find.text('Precious'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    expect(box, findsNothing);
    expect(await saved(), isEmpty);
  });

  testWidgets('PN-PLT-008 capture fits a phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await openApp(tester);
    await tester.tap(find.byTooltip('Quick capture'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'Words ' * 100);
    await tester.pumpAndSettle();
    expect(find.text('Save').hitTestable(), findsOneWidget);
  });
}
