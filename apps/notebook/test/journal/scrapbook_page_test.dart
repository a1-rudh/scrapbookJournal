import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/entry_draft.dart';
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
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tapText(tester, 'Journal');
    await tapText(tester, 'New entry');
  }

  Future<void> addPicture(WidgetTester tester, [Object? chosen]) async {
    pictures.next = chosen ?? (bytes: testPicture, mediaType: null);
    // Pictures are decoded by the engine, outside the test's clock.
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Add picture'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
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
        await data.pages.pictureBytes(piece.pictureId),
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

  testWidgets('PN-PLT-008 a phone can see the page at full size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openNewEntry(tester);
    await addPicture(tester);
    expect(find.byTooltip('Actual size'), findsOneWidget);
    final fitted = tester.getRect(find.byTooltip('Move picture')).size;

    await tester.tap(find.byTooltip('Actual size'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fit to screen'), findsOneWidget);
    // Handles stay the same size on the screen.
    expect(tester.getRect(find.byTooltip('Move picture')).size, fitted);
  });

  testWidgets('PN-PLT-008 a phone zooms the page by pinching', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openNewEntry(tester);
    await addPicture(tester);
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
    expect(find.byTooltip('Fit to screen'), findsOneWidget);

    // Pinching in stops at the fitted size.
    await pinch(120, 10);
    expect(pageWidth(), closeTo(fitted, 0.5));
    expect(find.byTooltip('Actual size'), findsOneWidget);
  });

  testWidgets('PN-PER-006 PN-PER-007 a picture is decoded at the size shown', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await openNewEntry(tester);
    await addPicture(tester);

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
