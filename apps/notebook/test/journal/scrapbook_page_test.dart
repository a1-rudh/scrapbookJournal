import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/entry_draft.dart';
import 'package:notebook/src/journal/code_text_controller.dart';
import 'package:notebook/src/journal/scrapbook_page.dart';
import 'package:notebook/src/pictures/picture_files.dart';
import 'package:notebook/src/pictures/picture_import.dart';
import 'package:notebook_core/notebook_core.dart';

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

  Future<void> openNewEntry(WidgetTester tester) async {
    // Wide enough for the whole page. Phones have a test of their own.
    final view = tester.view;
    if (view.physicalSize.width / view.devicePixelRatio >= 800) {
      tester.view.physicalSize = const Size(1000, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tapText(tester, 'Journal');
    await tapText(tester, 'New entry');
  }

  Future<void> addPicture(WidgetTester tester, [Object? chosen]) async {
    pictures.next = chosen ?? (bytes: testPicture, mediaType: null);
    // Pictures are decoded by the engine, outside the test's clock.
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

  Future<void> finishSaving(WidgetTester tester) async {
    await tester.pump(EntryDraft.saveDelay);
    await tester.pumpAndSettle();
  }

  Future<JournalEntry> theEntry() async =>
      (await data.journal.page(limit: 10)).single;

  Future<PicturePiece> thePiece() async =>
      (await data.pages.layoutOf((await theEntry()).id)).pictures.single;

  group('PN-EDT-007 PN-SCR-002 adding a picture', () {
    testWidgets('turns the page into a scrapbook page and saves it', (
      tester,
    ) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'At the sea');
      await addPicture(tester);
      expect(find.byType(ScrapbookPage), findsOneWidget);
      expect(find.byTooltip('Move picture'), findsOneWidget);
      // The writing is still there, in its box.
      expect(find.text('At the sea'), findsOneWidget);

      await finishSaving(tester);
      final entry = await theEntry();
      expect(entry.text, 'At the sea');
      final layout = await data.pages.layoutOf(entry.id);
      expect(layout.isScrapbook, isTrue);
      final piece = layout.pictures.single;
      expect(piece.aspectRatio, 2);
      expect(
        await data.pages.pictureBytes(piece.pictureId!),
        testPicture,
        reason: 'the picture is kept exactly as it was (PN-DAT-020)',
      );
    });

    testWidgets('a picture alone is enough to keep an entry', (tester) async {
      await openNewEntry(tester);
      await addPicture(tester);
      await tapText(tester, 'Done');
      expect((await thePiece()).aspectRatio, 2);
    });

    testWidgets('choosing nothing changes nothing', (tester) async {
      await openNewEntry(tester);
      await addPicture(tester, const PictureTooBig());
      expect(find.textContaining('larger than 50 MB'), findsOneWidget);
      expect(find.byType(ScrapbookPage), findsNothing);
    });

    testWidgets('a file that is not a picture is refused', (tester) async {
      await openNewEntry(tester);
      await addPicture(tester, (
        bytes: Uint8List.fromList('Not a picture'.codeUnits),
        mediaType: null,
      ));
      expect(find.textContaining("isn't a picture"), findsOneWidget);
      expect(find.byType(ScrapbookPage), findsNothing);
    });

    testWidgets('an entry opens again as a scrapbook page', (tester) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Seaside');
      await addPicture(tester);
      await tapText(tester, 'Done');
      await tapText(tester, 'Seaside');
      expect(find.byType(ScrapbookPage), findsOneWidget);

      // Nothing is chosen at first. A finger tap on the picture shows its
      // handles again.
      expect(find.byTooltip('Move picture'), findsNothing);
      await tester.ensureVisible(find.bySemanticsLabel('Picture'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Picture'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Move picture'), findsOneWidget);
      expect(find.byTooltip('Resize picture'), findsOneWidget);
    });
  });

  group('PN-EDT-008 moving and resizing with the handles', () {
    testWidgets('a picture moves and keeps its shape when resized', (
      tester,
    ) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Words');
      await addPicture(tester);
      await finishSaving(tester);
      final before = (await thePiece()).placement;

      await tester.drag(find.byTooltip('Move picture'), const Offset(-60, 40));
      await tester.drag(find.byTooltip('Resize picture'), const Offset(50, 0));
      await finishSaving(tester);
      final after = (await thePiece()).placement;
      expect(after.x, lessThan(before.x));
      expect(after.y, greaterThan(before.y));
      expect(after.width, greaterThan(before.width));
      expect(after.width / after.height, closeTo(2, 1e-9));
    });

    testWidgets('the writing box moves too', (tester) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Words');
      await addPicture(tester);
      await finishSaving(tester);
      final layout = await data.pages.layoutOf((await theEntry()).id);

      // Adding the picture scrolled down to it.
      await tester.ensureVisible(find.byTooltip('Move writing'));
      await tester.pumpAndSettle();
      await tester.drag(find.byTooltip('Move writing'), const Offset(30, 30));
      await finishSaving(tester);
      final moved = (await data.pages.layoutOf((await theEntry()).id)).writing!;
      expect(moved.x, greaterThan(layout.writing!.x));
      expect(moved.y, greaterThan(layout.writing!.y));
    });
  });

  group('PN-EDT-009 stacking and removing', () {
    Future<void> choose(WidgetTester tester, String option) async {
      await tester.tap(find.byTooltip('Picture options'));
      await tester.pumpAndSettle();
      await tapText(tester, option);
    }

    testWidgets('a picture goes behind the writing and back', (tester) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Words');
      await addPicture(tester);
      await choose(tester, 'Send to back');
      await finishSaving(tester);
      var layout = await data.pages.layoutOf((await theEntry()).id);
      expect(layout.pictures.single.placement.z, lessThan(layout.writing!.z));

      await choose(tester, 'Bring to front');
      await finishSaving(tester);
      layout = await data.pages.layoutOf((await theEntry()).id);
      expect(
        layout.pictures.single.placement.z,
        greaterThan(layout.writing!.z),
      );
    });

    testWidgets('PN-DAT-023 removing a picture can be undone', (tester) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Words');
      await addPicture(tester);
      await finishSaving(tester);
      final piece = await thePiece();

      await choose(tester, 'Remove from page');
      expect(find.byTooltip('Move picture'), findsNothing);
      await tapText(tester, 'Undo');
      await finishSaving(tester);
      expect(await thePiece(), piece);
    });
  });

  group('PN-EDT-007 text boxes', () {
    Future<PageLayout> theLayout() async =>
        data.pages.layoutOf((await theEntry()).id);

    Future<void> chooseFor(
      WidgetTester tester,
      String handle,
      String option,
    ) async {
      await tester.ensureVisible(find.byTooltip(handle).last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(handle).last);
      await tester.pumpAndSettle();
      await tapText(tester, option);
    }

    testWidgets('a box is added below and keeps its writing', (tester) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Main');
      await addFromMenu(tester, 'Text box');
      await tester.pumpAndSettle();
      expect(find.byType(ScrapbookPage), findsOneWidget);
      expect(find.byTooltip('Move text box'), findsOneWidget);

      await tester.enterText(find.byType(TextField).last, 'In a box');
      await finishSaving(tester);
      final layout = await theLayout();
      final box = layout.boxes.single;
      expect(box.text, 'In a box');
      expect(box.placement.y, greaterThan(layout.writing!.y));
      // Right below the short writing, not below the 14 empty lines of the
      // plain page, which go when the page turns into a scrapbook page.
      expect(box.placement.y, lessThan(layout.writing!.y + 9 * 28));
      expect((await theEntry()).text, 'Main');
    });

    testWidgets('a box alone is enough to keep an entry', (tester) async {
      await openNewEntry(tester);
      await addFromMenu(tester, 'Text box');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Only here');
      await tapText(tester, 'Done');
      expect((await theLayout()).boxes.single.text, 'Only here');
    });

    testWidgets('a box gets a look and a name', (tester) async {
      await openNewEntry(tester);
      await addFromMenu(tester, 'Text box');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'print(1)');
      await chooseFor(tester, 'Text box options', 'Code');
      await chooseFor(tester, 'Text box options', 'Name the box');
      await tester.enterText(find.byType(TextField).last, 'Python');
      await tapText(tester, 'Save');
      expect(find.text('Python'), findsOneWidget);
      // The writing has looks too.
      await chooseFor(tester, 'Writing options', 'Sticky note');

      await finishSaving(tester);
      final layout = await theLayout();
      expect(
        layout.boxes.single.style,
        const BoxStyle(look: BoxLook.code, label: 'Python'),
      );
      expect(layout.writingStyle.look, BoxLook.sticky);
    });

    testWidgets('PN-EDT-023 PN-EDT-024 a box gets a colour, and code a '
        'language that colours it', (tester) async {
      await openNewEntry(tester);
      await addFromMenu(tester, 'Text box');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'def f(): # hi');
      // Only a code box offers a language.
      await tester.tap(find.byTooltip('Text box options').last);
      await tester.pumpAndSettle();
      expect(find.text('Choose language'), findsNothing);
      await tapText(tester, 'Code');
      await chooseFor(tester, 'Text box options', 'Choose language');
      await tapText(tester, 'Python');
      await chooseFor(tester, 'Text box options', 'Colour');
      await tester.tap(find.byTooltip('Blue'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField).last);
      final code = field.controller! as CodeTextController;
      expect(code.language, CodeLanguage.python);
      final span = code.buildTextSpan(
        context: tester.element(find.byType(TextField).last),
        withComposing: false,
      );
      expect(span.children!.map((s) => (s as TextSpan).text), [
        'def',
        ' f(): ',
        '# hi',
      ]);

      // The menu now names the language, and plain text has no colours.
      await tester.tap(find.byTooltip('Text box options').last);
      await tester.pumpAndSettle();
      expect(find.text('Language: Python'), findsOneWidget);
      await tapText(tester, 'Plain');
      expect(code.language, isNull);

      await finishSaving(tester);
      expect(
        (await theLayout()).boxes.single.style,
        const BoxStyle(
          look: BoxLook.plain,
          colour: BoxColour.blue,
          language: CodeLanguage.python,
        ),
      );
    });

    testWidgets('writing more lines moves the box below down', (tester) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Main');
      await addFromMenu(tester, 'Text box');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Below');
      await tester.pumpAndSettle();
      final page = tester.state<ScrapbookPageState>(find.byType(ScrapbookPage));
      double boxTop() => page.widget.draft.layout.boxes.single.placement.y;
      final before = boxTop();

      await tester.enterText(
        find.byType(TextField).at(1),
        List.filled(10, 'A line').join('\n'),
      );
      await tester.pumpAndSettle();
      expect(boxTop(), greaterThan(before + 5 * 28));
      // Below all ten lines of the writing, not under them.
      final writing = page.widget.draft.layout.writing!;
      expect(boxTop(), greaterThan(writing.y + 10 * 28));
    });

    testWidgets('removing a box can be undone', (tester) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Main');
      await addFromMenu(tester, 'Text box');
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'Keep me');
      await chooseFor(tester, 'Text box options', 'Remove box');
      expect(find.text('Keep me'), findsNothing);
      await tapText(tester, 'Undo');
      expect(find.text('Keep me'), findsOneWidget);
      await finishSaving(tester);
      expect((await theLayout()).boxes.single.text, 'Keep me');
    });

    testWidgets('a double tap on an empty spot starts a box there', (
      tester,
    ) async {
      await openNewEntry(tester);
      await tester.enterText(find.byType(TextField).last, 'Main');
      await addPicture(tester);
      final layout = tester
          .state<ScrapbookPageState>(find.byType(ScrapbookPage))
          .widget
          .draft
          .layout;
      final picture = layout.pictures.single.placement;
      final page = tester.getRect(find.byType(FittedBox).last);
      final scale = page.width / Placement.pageWidth;
      final spot = page.topLeft + Offset(700, picture.y + 40) * scale;
      await tester.tapAt(spot);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(spot);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Move text box'), findsOneWidget);

      // A double tap on a box doesn't start another.
      await tester.tapAt(spot + const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(spot + const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Move text box'), findsOneWidget);
    });
  });

  testWidgets('PN-EDT-009 a picture can be turned', (tester) async {
    await openNewEntry(tester);
    await addPicture(tester);
    await tester.drag(find.byTooltip('Turn picture'), const Offset(-40, -80));
    await tapText(tester, 'Done');
    final turn = (await thePiece()).placement.rotation;
    expect(turn, isNot(0));
  });

  testWidgets('PN-PLT-008 a phone can see the page at full size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openNewEntry(tester);
    await addPicture(tester);
    await tester.tap(find.byTooltip('Whole page'));
    await tester.pumpAndSettle();
    final fitted = tester.getRect(find.byTooltip('Move picture')).size;

    // A phone has the zoom in the menu.
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Actual size');
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    expect(find.text('Fit to screen'), findsOneWidget);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    // Handles stay the same size on the screen.
    expect(tester.getRect(find.byTooltip('Move picture')).size, fitted);
  });

  testWidgets('PN-PLT-008 a phone zooms the page by pinching', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openNewEntry(tester);
    await addPicture(tester);
    await tester.tap(find.byTooltip('Whole page'));
    await tester.pumpAndSettle();
    double pageWidth() => tester.getSize(find.byType(FittedBox).last).width;
    final fitted = pageWidth();
    expect(fitted, lessThan(360));

    Future<void> pinch(double from, double to) async {
      final middle = tester.getCenter(find.byType(ScrapbookPage));
      final a = await tester.startGesture(middle - Offset(from, 0));
      final b = await tester.startGesture(middle + Offset(from, 0));
      for (var i = 1; i <= 10; i++) {
        final spread = from + (to - from) * i / 10;
        await a.moveTo(middle - Offset(spread, 0));
        await b.moveTo(middle + Offset(spread, 0));
        await tester.pump();
      }
      await a.up();
      await b.up();
      await tester.pumpAndSettle();
    }

    await pinch(40, 120);
    expect(pageWidth(), closeTo(fitted * 3, 1));

    // Pinching in stops at the fitted size.
    await pinch(120, 10);
    expect(pageWidth(), closeTo(fitted, 0.5));
  });

  testWidgets('PN-PER-006 PN-PER-007 a picture is decoded at the size shown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openNewEntry(tester);
    await addPicture(tester);
    await tester.tap(find.byTooltip('Whole page'));
    await tester.pumpAndSettle();

    // The picture is 400 pixels wide but shown less than 200 wide on this
    // narrow screen, so it is decoded at the next step of 256 pixels.
    final image = tester.widget<Image>(find.byType(Image)).image;
    expect(image, isA<ResizeImage>());
    expect((image as ResizeImage).width, 256);
  });

  test('the kind of picture is read from its first bytes', () {
    expect(mediaTypeOf(testPicture), 'image/png');
    expect(
      mediaTypeOf(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0])),
      'image/jpeg',
    );
    expect(mediaTypeOf(Uint8List(3)), 'application/octet-stream');
  });
}
