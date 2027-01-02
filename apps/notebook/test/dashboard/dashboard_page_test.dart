import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/dashboard/notebook_card.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  /// Opens the home page in a window tall enough for every shelf, as only
  /// what is in view is built.
  Future<void> open(
    WidgetTester tester,
    List<Notebook> notebooks, {
    Size size = const Size(800, 1000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final notebook in notebooks) {
      await data.saveNotebook(notebook);
    }
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String name, String action) async {
    await tester.tap(find.byTooltip('Options for $name'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  List<String> cardNames(WidgetTester tester) => [
    for (final card in tester.widgetList<NotebookCard>(
      find.byType(NotebookCard),
    ))
      card.notebook.name,
  ];

  testWidgets('PN-UI-002 PN-UI-003 create a notebook', (tester) async {
    await open(tester, []);
    await tester.tap(find.text('New notebook'));
    await tester.pumpAndSettle();

    // A blank name can't be used.
    await tester.enterText(find.byType(TextField), '   ');
    await tester.pump();
    final create = find.widgetWithText(FilledButton, 'Create');
    expect(tester.widget<FilledButton>(create).onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Travel');
    await tester.pump();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(cardNames(tester), ['Travel']);
  });

  testWidgets('PN-UI-003 cancelling creates nothing', (tester) async {
    await open(tester, []);
    await tester.tap(find.text('New notebook'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Travel');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(cardNames(tester), isEmpty);
  });

  testWidgets('PN-UI-003 PN-DAT-001 rename keeps the id', (tester) async {
    final notebook = Notebook.create(name: 'Travel');
    await open(tester, [notebook]);
    await choose(tester, 'Travel', 'Rename');
    await tester.enterText(find.byType(TextField), 'Trips');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(cardNames(tester), ['Trips']);
    expect((await data.notebooks.find(notebook.id))?.name, 'Trips');
  });

  testWidgets('PN-UI-004 pinned notebooks come first', (tester) async {
    await open(tester, [
      Notebook.create(name: 'Old', now: DateTime.utc(2026)),
      Notebook.create(name: 'New', now: DateTime.utc(2026, 2)),
    ]);
    expect(cardNames(tester), ['New', 'Old']);

    await choose(tester, 'Old', 'Pin');
    expect(cardNames(tester), ['Old', 'New']);
    expect(find.byIcon(Icons.push_pin), findsOneWidget);

    await choose(tester, 'Old', 'Unpin');
    expect(cardNames(tester), ['New', 'Old']);
  });

  testWidgets('PN-UI-003 archive, then restore', (tester) async {
    await open(tester, [Notebook.create(name: 'Travel')]);
    await choose(tester, 'Travel', 'Archive');
    expect(cardNames(tester), isEmpty);

    await tester.tap(find.text('Archived (1)'));
    await tester.pumpAndSettle();
    expect(cardNames(tester), ['Travel']);

    await choose(tester, 'Travel', 'Restore');
    expect(cardNames(tester), isEmpty);
    await tester.tap(find.text('Back to my notebooks'));
    await tester.pumpAndSettle();
    expect(cardNames(tester), ['Travel']);
  });

  testWidgets('PN-UI-003 undo an archive', (tester) async {
    await open(tester, [Notebook.create(name: 'Travel')]);
    await choose(tester, 'Travel', 'Archive');
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(cardNames(tester), ['Travel']);
  });

  testWidgets('PN-PLT-008 cards fit a phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    // The test fails by itself if anything overflows.
    await open(tester, [
      Notebook.create(name: 'A very long notebook name that keeps going ' * 3),
      Notebook.create(name: 'Travel').pin(),
    ], size: const Size(360, 640));
    // At this size the cards start below the fold, so scroll to them.
    await tester.scrollUntilVisible(
      find.byTooltip('Options for Travel'),
      100,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.byTooltip('Options for Travel'));
    await tester.pumpAndSettle();
    expect(find.byType(NotebookCard), findsNWidgets(2));
    await choose(tester, 'Travel', 'Unpin');
    expect(find.byIcon(Icons.push_pin), findsNothing);
  });
}
