import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/covers/cover_picture.dart';
import 'package:notebook/src/dashboard/notebook_card.dart';
import 'package:notebook/src/dashboard/shelves.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/entry_card.dart';
import 'package:notebook/src/journal/page_draft.dart';
import 'package:notebook/src/pictures/picture_files.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late FakePictureFiles pictures;
  late AppData data;

  setUp(() {
    pictures = FakePictureFiles()..willChoose(testPicture);
    data = emptyData(pictureFiles: pictures);
  });

  /// Pictures are decoded by the engine, outside the test's clock.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
    }
    await tester.pumpAndSettle();
  }

  void useWindow(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> openApp(WidgetTester tester) async {
    await tester.pumpWidget(appWith(data));
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).last);
    await settle(tester);
  }

  Future<void> chooseCover(WidgetTester tester, String tooltip) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
    await tapText(tester, 'Cover picture…');
  }

  /// A cover that is in the notes already.
  Future<Cover> storedCover({double x = 0, double y = 0}) async {
    final picture = await data.pages.addPicture(
      testPicture,
      mediaType: 'image/png',
      width: 400,
      height: 200,
    );
    return Cover(pictureId: picture.id, x: x, y: y);
  }

  Finder position() => find.bySemanticsLabel('Position of the cover picture');

  group('PN-UI-018 a notebook cover', () {
    late Notebook notebook;

    setUp(() async {
      notebook = Notebook.create(name: 'Calculus');
      await data.saveNotebook(notebook);
    });

    Future<Cover?> saved() async =>
        (await data.notebooks.find(notebook.id))!.cover;

    testWidgets('is chosen, positioned and shown on the card', (tester) async {
      await openApp(tester);
      expect(find.byType(CoverPicture), findsNothing);
      await chooseCover(tester, 'Options for Calculus');

      // The picture is 400 by 200, so in a card 180 by 250 it is 500 wide and
      // 320 of that sticks out. Dragging it right shows more of its left.
      expect(position(), findsOneWidget);
      await tester.timedDrag(
        position(),
        const Offset(80, 0),
        const Duration(milliseconds: 300),
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Save');

      final cover = (await saved())!;
      expect(cover.x, inInclusiveRange(-0.55, -0.35));
      expect(cover.y, 0);
      expect(await data.pages.pictureBytes(cover.pictureId), testPicture);
      expect(
        find.descendant(
          of: find.byType(NotebookCard),
          matching: find.byType(CoverPicture),
        ),
        findsOneWidget,
      );
      expect(find.text('Calculus'), findsOneWidget);
    });

    testWidgets('can be dragged no further than its edge', (tester) async {
      await openApp(tester);
      await chooseCover(tester, 'Options for Calculus');
      await tester.drag(position(), const Offset(-900, 0));
      await tester.pumpAndSettle();
      await tapText(tester, 'Save');
      expect((await saved())!.x, 1);
    });

    testWidgets('can be moved again, and removed', (tester) async {
      final cover = await storedCover(x: 1);
      await data.saveNotebook(notebook.withCover(cover));
      await openApp(tester);
      await chooseCover(tester, 'Options for Calculus');
      // It opens as it was, so saving changes nothing.
      await tapText(tester, 'Save');
      expect(await saved(), cover);

      await chooseCover(tester, 'Options for Calculus');
      await tapText(tester, 'Remove cover');
      expect(await saved(), isNull);
      expect(find.byType(CoverPicture), findsNothing);
    });

    testWidgets('cancelling changes nothing', (tester) async {
      await openApp(tester);
      await chooseCover(tester, 'Options for Calculus');
      await tapText(tester, 'Cancel');
      expect(await saved(), isNull);

      // Nor does closing the device's own window.
      pictures.next = null;
      await chooseCover(tester, 'Options for Calculus');
      expect(find.byType(AlertDialog), findsNothing);
      expect(await saved(), isNull);
    });

    testWidgets('a file that is not a picture is refused', (tester) async {
      pictures.willChoose(Uint8List.fromList('Not a picture'.codeUnits));
      await openApp(tester);
      await chooseCover(tester, 'Options for Calculus');
      expect(find.textContaining("isn't a picture"), findsOneWidget);

      pictures.next = const PictureTooBig();
      await tapText(tester, 'Choose another');
      expect(find.textContaining('larger than 50 MB'), findsOneWidget);

      pictures.willChoose(testPicture);
      await tapText(tester, 'Choose another');
      expect(find.textContaining('larger than 50 MB'), findsNothing);
      await tapText(tester, 'Save');
      expect(await saved(), isNotNull);
    });

    testWidgets('a missing picture leaves the coloured cover', (tester) async {
      await data.saveNotebook(
        notebook.withCover(Cover(pictureId: EntityId.generate())),
      );
      await openApp(tester);
      expect(find.text('Calculus'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await chooseCover(tester, 'Options for Calculus');
      expect(find.text('The picture is missing'), findsOneWidget);
      await tapText(tester, 'Remove cover');
      expect(await saved(), isNull);
    });
  });

  group('PN-UI-018 an entry cover', () {
    late JournalEntry entry;

    setUp(() async {
      entry = JournalEntry.create(title: 'Hampi', text: 'We came at sunrise.');
      await data.saveEntry(entry);
    });

    Future<JournalEntry> saved() async => (await data.journal.find(entry.id))!;

    testWidgets('is chosen from its tile, and shows on the tile and card', (
      tester,
    ) async {
      await openApp(tester);
      await chooseCover(tester, 'Options for Hampi');
      // One preview for the card and one for the tile.
      expect(position(), findsNWidgets(2));
      await tapText(tester, 'Save');
      expect((await saved()).cover, isNotNull);
      expect((await saved()).text, 'We came at sunrise.');
      Finder coverOn(Type card) => find.descendant(
        of: find.byType(card),
        matching: find.byType(CoverPicture),
      );
      expect(coverOn(EntryTile), findsOneWidget);
      await tapText(tester, 'Journal');
      expect(coverOn(EntryCard), findsOneWidget);
    });

    testWidgets('fits on a small phone with large text', (tester) async {
      useWindow(tester, const Size(360, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await data.saveEntry(entry.withCover(await storedCover()));
      await data.saveNotebook(
        Notebook.create(name: 'A notebook with a rather long name')
            .withCover(await storedCover())
            .pin(),
      );
      await openApp(tester);
      Future<void> scrollTo(Finder finder) async {
        await tester.scrollUntilVisible(
          finder,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await settle(tester);
      }

      await scrollTo(find.byTooltip('Options for Hampi'));
      await chooseCover(tester, 'Options for Hampi');
      expect(position(), findsNWidgets(2));
      await tapText(tester, 'Cancel');
      await scrollTo(find.byType(NotebookCard));
      await tester.tap(find.text('Journal'));
      await settle(tester);
      expect(find.byType(CoverPicture), findsOneWidget);
      // An overflow would have failed the test.
    });

    testWidgets('is added from the writing page and kept while writing', (
      tester,
    ) async {
      useWindow(tester, const Size(1300, 1000));
      await openApp(tester);
      await tapText(tester, 'Hampi');
      await tapText(tester, 'Add a cover');
      await tapText(tester, 'Save');
      expect(find.text('Change cover'), findsOneWidget);
      await tester.pump(PageDraft.saveDelay);
      await settle(tester);
      final cover = (await saved()).cover;
      expect(cover, isNotNull);

      await tester.enterText(find.text('We came at sunrise.'), 'We left.');
      await tapText(tester, 'Done');
      expect((await saved()).text, 'We left.');
      expect((await saved()).cover, cover);
    });

    testWidgets('can be a picture that is on its page', (tester) async {
      useWindow(tester, const Size(1300, 1000));
      final onPage = await storedCover();
      await data.savePageLayout(
        entry.id,
        PageLayout.plain.withPicture(
          Picture(
            id: onPage.pictureId,
            mediaType: 'image/png',
            width: 400,
            height: 200,
          ),
          textBottom: 200,
        ),
      );
      await openApp(tester);
      await tapText(tester, 'Hampi');
      await tester.tap(find.bySemanticsLabel('Picture'));
      await settle(tester);
      await tester.tap(find.byTooltip('Picture options'));
      await settle(tester);
      await tapText(tester, 'Use as cover');
      await tapText(tester, 'Save');
      await tapText(tester, 'Done');
      // The same picture, not a copy (PN-DAT-022).
      expect((await saved()).cover, onPage);
    });
  });

  testWidgets('without a way to choose pictures, covers are not offered', (
    tester,
  ) async {
    await data.saveNotebook(Notebook.create(name: 'Calculus'));
    final without = AppData(
      notebooks: data.notebooks,
      journal: data.journal,
      documents: data.documents,
      tags: data.tags,
      collections: data.collections,
      trash: data.trash,
      pages: data.pages,
      templates: data.templates,
      keepsNotes: true,
    );
    await tester.pumpWidget(appWith(without));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Options for Calculus'));
    await tester.pumpAndSettle();
    expect(find.text('Cover picture…'), findsNothing);
    // Only Linux has no window for choosing pictures yet.
  }, skip: !Platform.isLinux);
}
