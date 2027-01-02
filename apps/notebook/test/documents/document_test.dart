import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/documents/document_shelf.dart';
import 'package:notebook/src/documents/page_thumbnail.dart';
import 'package:notebook/src/journal/page_draft.dart';
import 'package:notebook/src/journal/reading_column.dart';
import 'package:notebook/src/journal/scrapbook_page.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

/// The size of the owner's phone, and of a window on a PC.
const _phone = Size(346, 750), _pc = Size(1280, 900);

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  Future<void> start(WidgetTester tester, {Size size = _pc}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
  }

  /// A document with a page for each of [texts].
  Future<Document> make(
    String title,
    List<String> texts, {
    EntityId? notebookId,
  }) async {
    final document = Document.create(title: title, notebookId: notebookId);
    await data.saveDocument(document);
    for (final text in texts) {
      final others = await data.documents.pagesOf(document.id);
      await data.savePage(
        DocumentPage.create(documentId: document.id, others: others),
        text: text,
      );
    }
    return document;
  }

  Future<List<DocumentPage>> pagesOf(Document document) =>
      data.documents.pagesOf(document.id);

  Future<List<String>> textsOf(Document document) async => [
    for (final page in await pagesOf(document))
      await data.documents.textOf(page.id),
  ];

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // On a phone it can be further down the home page, not built yet.
    for (var i = 0; i < 20 && finder.evaluate().isEmpty; i++) {
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -150),
      );
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(finder.first);
    await tester.pumpAndSettle();
    await tester.tap(finder.first);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, String title) =>
      tap(tester, find.widgetWithText(DocumentTile, title));

  /// What is written on the open page.
  String writing(WidgetTester tester) => tester
      .widgetList<TextField>(find.byType(TextField))
      .last
      .controller!
      .text;

  Future<void> choose(WidgetTester tester, String menu, String item) async {
    await tap(tester, find.byTooltip(menu));
    await tester.tap(find.text(item).last);
    await tester.pumpAndSettle();
  }

  group('PN-DOC-001 PN-DOC-005 AT-002 a document', () {
    testWidgets('is started from the home page and saves itself', (
      tester,
    ) async {
      await start(tester);
      await tap(tester, find.text('New document'));
      await tester.enterText(find.byType(TextField), 'Plan');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Create'));
      // Ready for writing on its first page.
      await tester.enterText(find.byType(TextField).last, 'First');
      await tester.pump(PageDraft.saveDelay);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Add page'));
      expect(writing(tester), '');
      await tester.enterText(find.byType(TextField).first, 'Ideas');
      await tester.enterText(find.byType(TextField).last, 'Second');
      await tester.pumpAndSettle();
      // Turning the page saves what was just written.
      await tap(tester, find.text('Page 1'));
      expect(writing(tester), 'First');
      final document = (await data.documents.list()).single.document;
      expect(await textsOf(document), ['First', 'Second']);
      expect((await pagesOf(document)).last.title, 'Ideas');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(DocumentTile, 'Plan'), findsOneWidget);
      expect(find.text('2 pages'), findsOneWidget);
      expect(find.text('Changed today'), findsOneWidget);
    });

    testWidgets('on a phone turns pages and adds one after the open one', (
      tester,
    ) async {
      final document = await make('Plan', ['One', 'Two', 'Three']);
      await start(tester, size: _phone);
      await open(tester, 'Plan');
      expect(find.text('Page 1 of 3'), findsOneWidget);
      await tap(tester, find.byTooltip('Next page'));
      expect(writing(tester), 'Two');
      await tap(tester, find.byTooltip('Add page'));
      expect(find.text('Page 3 of 4'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'New');
      await tap(tester, find.byTooltip('Previous page'));
      expect(writing(tester), 'Two');
      expect(await textsOf(document), ['One', 'Two', 'New', 'Three']);
      // PN-DOC-007 all pages, as small pictures.
      await tap(tester, find.text('Page 2 of 4'));
      expect(find.byType(PageThumbnail), findsNWidgets(4));
      await tap(tester, find.text('Page 4'));
      expect(writing(tester), 'Three');
      expect(find.byType(PageThumbnail), findsNothing);
    });

    testWidgets('PN-DOC-010 holds boxes and drawings, as an entry does', (
      tester,
    ) async {
      final document = await make('Plan', ['One', 'Two']);
      await start(tester);
      await open(tester, 'Plan');
      await addFromMenu(tester, 'Text box');
      await tester.enterText(find.byType(TextField).last, 'In a box');
      await addFromMenu(tester, 'Drawing');
      expect(find.byType(ScrapbookPage), findsOneWidget);
      await tap(tester, find.text('Page 2'));
      expect(find.byType(ScrapbookPage), findsNothing);
      await tap(tester, find.text('Page 1'));
      expect(writing(tester), 'In a box');
      final layout = await data.pages.layoutOf(
        (await pagesOf(document)).first.id,
      );
      expect(layout.boxes.single.text, 'In a box');
      expect(layout.drawings, hasLength(1));
      await tester.pageBack();
      await tester.pumpAndSettle();
      // And reads as one column on a phone.
      tester.view.physicalSize = _phone;
      await tester.pumpAndSettle();
      await open(tester, 'Plan');
      expect(find.byType(ReadingColumn), findsOneWidget);
    });

    testWidgets('turns pages with Ctrl+Page Down and Ctrl+Page Up', (
      tester,
    ) async {
      await make('Plan', ['One', 'Two']);
      await start(tester);
      await open(tester, 'Plan');
      Future<void> press(LogicalKeyboardKey key) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.sendKeyEvent(key);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await tester.pumpAndSettle();
      }

      await press(LogicalKeyboardKey.pageDown);
      expect(writing(tester), 'Two');
      await press(LogicalKeyboardKey.pageDown);
      expect(writing(tester), 'Two');
      // Also from inside the writing.
      await tester.tap(find.byType(TextField).last);
      await press(LogicalKeyboardKey.pageUp);
      expect(writing(tester), 'One');
    });
  });

  group('PN-DOC-005 the list of pages', () {
    testWidgets('puts a page in another place', (tester) async {
      final document = await make('Plan', ['One', 'Two', 'Three']);
      await start(tester);
      await open(tester, 'Plan');
      final ids = [for (final page in await pagesOf(document)) page.id];
      await choose(tester, 'Options for Page 1', 'Move later');
      expect(await textsOf(document), ['Two', 'One', 'Three']);
      // The open page stays open.
      expect(writing(tester), 'One');
      // With a finger, hold it first.
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Page 3')),
      );
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, -30));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(await textsOf(document), ['Three', 'Two', 'One']);
      expect({for (final page in await pagesOf(document)) page.id}, {...ids});
    });

    testWidgets('moves a page to the trash, and back with Undo', (
      tester,
    ) async {
      final document = await make('Plan', ['One', 'Two', 'Three']);
      await start(tester);
      await open(tester, 'Plan');
      await tap(tester, find.text('Page 2'));
      await tester.enterText(find.byType(TextField).last, 'Two, longer');
      await choose(tester, 'Options for Page 2', 'Move page to trash');
      // The next page takes its place.
      expect(writing(tester), 'Three');
      expect(await textsOf(document), ['One', 'Three']);
      await tap(tester, find.text('Undo'));
      expect(await textsOf(document), ['One', 'Two, longer', 'Three']);
    });

    testWidgets('a document can lose its last page and get a new one', (
      tester,
    ) async {
      final document = await make('Plan', ['One']);
      await start(tester, size: _phone);
      await open(tester, 'Plan');
      await tap(tester, find.text('Page 1 of 1'));
      await choose(tester, 'Options for Page 1', 'Move page to trash');
      // The list is still open over the page.
      await tester.tapAt(const Offset(170, 20));
      await tester.pumpAndSettle();
      expect(find.text('This document has no pages'), findsOneWidget);
      await tap(tester, find.text('Add page'));
      expect(writing(tester), '');
      expect(await textsOf(document), ['']);
    });

    testWidgets('PN-DOC-008 AT-004 moves a page to another document', (
      tester,
    ) async {
      final from = await make('From', ['One', 'Two']);
      final to = await make('To', ['Here']);
      await start(tester);
      await open(tester, 'From');
      final id = (await pagesOf(from)).first.id;
      await choose(
        tester,
        'Options for Page 1',
        'Move to another document\u2026',
      );
      await tap(tester, find.widgetWithText(ListTile, 'To'));
      expect(writing(tester), 'Two');
      expect(await textsOf(from), ['Two']);
      expect(await textsOf(to), ['Here', 'One']);
      expect((await pagesOf(to)).last.id, id);
      expect(find.text('"Page 1" moved to "To"'), findsOneWidget);
    });
  });

  group('PN-DOC-012 where documents are', () {
    testWidgets('a notebook has them in a row above the entries', (
      tester,
    ) async {
      final notebook = Notebook.create(name: 'Work');
      await data.saveNotebook(notebook);
      await make('Loose', ['x']);
      await make('Inside', ['y'], notebookId: notebook.id);
      await data.saveEntry(
        JournalEntry.create(title: 'An entry', notebookId: notebook.id),
      );
      await start(tester, size: _phone);
      expect(find.widgetWithText(DocumentTile, 'Loose'), findsOneWidget);
      expect(find.widgetWithText(DocumentTile, 'Inside'), findsNothing);
      await tap(tester, find.text('Work'));
      expect(find.widgetWithText(DocumentTile, 'Inside'), findsOneWidget);
      expect(find.widgetWithText(DocumentTile, 'Loose'), findsNothing);
      expect(
        tester.getTopLeft(find.byType(DocumentTile)).dy,
        lessThan(tester.getTopLeft(find.text('An entry')).dy),
      );
      // One started here goes in the notebook.
      await tap(tester, find.byTooltip('New document'));
      await tester.enterText(find.byType(TextField), 'Another');
      await tester.pumpAndSettle();
      await tap(tester, find.text('Create'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(DocumentTile), findsNWidgets(2));
    });

    testWidgets('AT-003 one moves into a notebook and out again', (
      tester,
    ) async {
      final notebook = Notebook.create(name: 'Work');
      await data.saveNotebook(notebook);
      final document = await make('Plan', ['One']);
      await start(tester);
      await choose(tester, 'Options for Plan', 'Move to a notebook\u2026');
      await tap(tester, find.widgetWithText(ListTile, 'Work'));
      expect(find.byType(DocumentTile), findsNothing);
      final moved = (await data.documents.find(document.id))!;
      expect(moved.notebookId, notebook.id);
      expect(find.text('"Plan" moved to "Work"'), findsOneWidget);
      await tap(tester, find.text('Work'));
      await open(tester, 'Plan');
      // Its notebook shows under its title.
      expect(find.textContaining('Work  \u00b7'), findsOneWidget);
      await choose(tester, 'More', 'Move to a notebook\u2026');
      await tap(tester, find.text('No notebook'));
      expect((await data.documents.find(document.id))!.notebookId, isNull);
    });

    testWidgets('one can be renamed from its page', (tester) async {
      final document = await make('Plan', ['One']);
      await start(tester);
      await open(tester, 'Plan');
      await choose(tester, 'More', 'Rename document\u2026');
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'New plan',
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('Rename'));
      expect(find.text('New plan'), findsOneWidget);
      expect((await data.documents.find(document.id))!.title, 'New plan');
    });
  });

  group('PN-DOC-013 PN-DOC-014 AT-007 the trash', () {
    testWidgets('takes a document with its pages, and gives them back', (
      tester,
    ) async {
      final document = await make('Plan', ['One', 'Two']);
      await start(tester);
      await open(tester, 'Plan');
      await tester.enterText(find.byType(TextField).last, 'One, longer');
      await choose(tester, 'More', 'Move document to trash');
      expect(find.byType(DocumentTile), findsNothing);
      await tap(tester, find.text('Trash (1)'));
      expect(find.textContaining('Document with 2 pages'), findsOneWidget);
      await tap(tester, find.text('Restore'));
      expect(await textsOf(document), ['One, longer', 'Two']);
    });

    testWidgets('says which document a page came from', (tester) async {
      final document = await make('Plan', ['One', 'Two']);
      await data.trashPage((await pagesOf(document)).first.id);
      await start(tester, size: _phone);
      await tap(tester, find.text('Trash (1)'));
      expect(find.text('Untitled page'), findsOneWidget);
      expect(find.textContaining('Page of "Plan"'), findsOneWidget);
      await tap(tester, find.byTooltip('Delete forever'));
      await tap(tester, find.text('Delete forever').last);
      expect(await textsOf(document), ['Two']);
      expect(await data.trash.list(), isEmpty);
    });

    testWidgets('PN-DAT-037 a notebook asks about its documents too', (
      tester,
    ) async {
      final notebook = Notebook.create(name: 'Work');
      await data.saveNotebook(notebook);
      await make('Goes', ['x'], notebookId: notebook.id);
      final stays = await make('Stays', ['y'], notebookId: notebook.id);
      await data.saveEntry(
        JournalEntry.create(title: 'An entry', notebookId: notebook.id),
      );
      await start(tester);
      await choose(tester, 'Options for Work', 'Move to trash');
      await tap(tester, find.text('Goes'));
      await tap(tester, find.text('An entry'));
      await tap(tester, find.text('Move to trash with 1 entry and 1 document'));
      final loose = await data.documents.list(onlyUnfiled: true);
      expect(loose.single.document.id, stays.id);
      expect(find.widgetWithText(DocumentTile, 'Stays'), findsOneWidget);
      await tap(tester, find.text('Trash (1)'));
      expect(
        find.textContaining('with 1 entry and 1 document'),
        findsOneWidget,
      );
    });
  });

  testWidgets('everything fits a phone with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final notebook = Notebook.create(name: 'A long name for a notebook');
    await data.saveNotebook(notebook);
    await make('A very long title for a document that keeps going', [
      'One',
      'Two',
    ], notebookId: notebook.id);
    await make('Loose, also with quite a long title', ['One', 'Two']);
    // The test fails by itself if anything overflows.
    await start(tester, size: _phone);
    await tap(tester, find.text('Loose, also with quite a long title'));
    await tap(tester, find.text('Page 1 of 2'));
    await tap(tester, find.text('Page 2'));
    expect(writing(tester), 'Two');
    await tester.pageBack();
    await tester.pumpAndSettle();
  });
}
