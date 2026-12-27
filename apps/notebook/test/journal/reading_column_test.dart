import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/entry_draft.dart';
import 'package:notebook/src/journal/reading_column.dart';
import 'package:notebook/src/journal/scrapbook_page.dart';

import '../test_data.dart';

void main() {
  late FakePictureFiles pictures;
  late AppData data;

  setUp(() {
    pictures = FakePictureFiles();
    data = emptyData(pictureFiles: pictures);
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> openNewEntry(
    WidgetTester tester, {
    double width = 360,
    double height = 720,
  }) async {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tapText(tester, 'Journal');
    await tapText(tester, 'New entry');
  }

  Future<void> addPicture(WidgetTester tester) async {
    pictures.next = (bytes: testPicture, mediaType: null);
    await tester.tap(find.byTooltip('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Picture').last);
    // The menu closes, then the picture is decoded by the engine, outside
    // the test's clock.
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
    }
    await tester.pumpAndSettle();
  }

  Future<void> addTextBox(WidgetTester tester, String text) async {
    await addFromMenu(tester, 'Text box');
    await tester.pumpAndSettle();
    // A new box is ready for writing.
    await tester.enterText(find.byType(EditableText).last, text);
    await tester.pump();
  }

  double topOf(WidgetTester tester, Finder finder) =>
      tester.getTopLeft(finder).dy;

  group('PN-EDT-019 a phone reads a scrapbook page as one column', () {
    testWidgets('the writing first, then everything in the order added', (
      tester,
    ) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(EditableText).at(1), 'My day');
      await addTextBox(tester, 'First box');
      await addPicture(tester);
      await addTextBox(tester, 'Second box');

      expect(find.byType(ReadingColumn), findsOneWidget);
      expect(find.byType(ScrapbookPage), findsNothing);
      // Nothing is moved here, so there are no handles.
      expect(find.byTooltip('Move picture'), findsNothing);
      final tops = [
        topOf(tester, find.text('My day')),
        topOf(tester, find.text('First box')),
        topOf(tester, find.byType(Image)),
        topOf(tester, find.text('Second box')),
      ];
      expect([...tops]..sort(), tops);
      // The picture fits the column.
      expect(tester.getSize(find.byType(Image)).width, lessThan(360));
    });

    testWidgets('writing in the column is kept on the page', (tester) async {
      await openNewEntry(tester);
      await addTextBox(tester, 'Written on the phone');
      await tester.pump(EntryDraft.saveDelay);
      await tester.pumpAndSettle();

      final entry = (await data.journal.page(limit: 10)).single;
      final layout = await data.pages.layoutOf(entry.id);
      expect(layout.boxes.single.text, 'Written on the phone');
    });

    testWidgets('a button shows the whole page, and back', (tester) async {
      await openNewEntry(tester);
      await addPicture(tester);
      expect(find.byType(ReadingColumn), findsOneWidget);

      await tester.tap(find.byTooltip('Whole page'));
      await tester.pumpAndSettle();
      expect(find.byType(ScrapbookPage), findsOneWidget);
      expect(find.byTooltip('Move picture'), findsOneWidget);

      await tester.tap(find.byTooltip('Reading view'));
      await tester.pumpAndSettle();
      expect(find.byType(ReadingColumn), findsOneWidget);
    });

    testWidgets('a tablet opens the whole page, and can read the column', (
      tester,
    ) async {
      await openNewEntry(tester, width: 800, height: 1280);
      await addPicture(tester);
      expect(find.byType(ScrapbookPage), findsOneWidget);

      await tester.tap(find.byTooltip('Reading view'));
      await tester.pumpAndSettle();
      expect(find.byType(ReadingColumn), findsOneWidget);
    });

    testWidgets('a wide window shows the whole page', (tester) async {
      await openNewEntry(tester, width: 1000);
      await addPicture(tester);
      expect(find.byType(ScrapbookPage), findsOneWidget);
      expect(find.byTooltip('Whole page'), findsNothing);
    });

    testWidgets('a box added in the column goes below everything on the page', (
      tester,
    ) async {
      await openNewEntry(tester);
      await addPicture(tester);
      await addTextBox(tester, 'Below');
      await tapText(tester, 'Done');

      final entry = (await data.journal.page(limit: 10)).single;
      final layout = await data.pages.layoutOf(entry.id);
      expect(
        layout.boxes.single.placement.y,
        greaterThan(layout.pictures.single.placement.bottom),
      );
    });
  });
}
