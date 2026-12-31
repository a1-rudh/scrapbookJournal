import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/entry_draft.dart';
import 'package:notebook/src/journal/entry_editor_page.dart';
import 'package:notebook/src/journal/mood_picker.dart';
import 'package:notebook/src/journal/page_photo.dart';
import 'package:notebook/src/journal/reading_column.dart';
import 'package:notebook/src/journal/scrapbook_page.dart';
import 'package:notebook/src/journal/text_box_field.dart';
import 'package:notebook/src/templates/template_picker.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late FakePictureFiles pictures;
  late AppData data;

  setUp(() {
    pictures = FakePictureFiles();
    data = emptyData(pictureFiles: pictures);
  });

  void useWindow(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  const pc = Size(1300, 1000), phone = Size(392, 800);

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openTemplate(WidgetTester tester, String name) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Journal').last);
    await tap(tester, find.byType(TemplateButton));
    await tap(tester, find.text(name));
  }

  Future<List<JournalEntry>> entries() => data.journal.page(limit: 10);

  /// The box named [label], to write in.
  Finder boxNamed(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is TextBoxField && widget.style.label == label,
    ),
    matching: find.byType(TextField),
  );

  group('PN-UI-009 starting from a template', () {
    testWidgets('gives named boxes that say what to write', (tester) async {
      useWindow(tester, pc);
      await openTemplate(tester, 'Gratitude');
      expect(find.byType(ScrapbookPage), findsOneWidget);
      expect(find.text('Three good things'), findsOneWidget);
      expect(find.textContaining('Small things count'), findsOneWidget);
      expect(find.text('Someone who helped me'), findsOneWidget);
      expect(find.text('Add a picture'), findsOneWidget);

      await tester.enterText(boxNamed('Someone who helped me'), 'Asha');
      await tap(tester, find.text('Done'));
      final entry = (await entries()).single;
      expect(entry.title, 'Gratitude');
      expect(entry.text, isEmpty, reason: 'a prompt is not writing');
      final layout = await data.pages.layoutOf(entry.id);
      expect([for (final box in layout.boxes) box.text], ['Asha', '']);

      // The prompts are still there for next time.
      await tap(tester, find.text('Gratitude'));
      expect(find.textContaining('Small things count'), findsOneWidget);
    });

    testWidgets('and leaving it as it is keeps nothing', (tester) async {
      useWindow(tester, pc);
      for (final template in builtInTemplates) {
        await openTemplate(tester, template.name);
        await tester.pump(EntryDraft.saveDelay * 2);
        await tap(tester, find.text('Done'));
        expect(await entries(), isEmpty, reason: template.name);
        expect(find.byType(SnackBar), findsNothing, reason: template.name);
        expect(find.byType(EntryEditorPage), findsNothing);
      }
    });

    testWidgets('puts it in the notebook it was started in', (tester) async {
      useWindow(tester, pc);
      final notebook = Notebook.create(name: 'Family');
      await data.saveNotebook(notebook);
      await tester.pumpWidget(appWith(data));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Family'));
      await tap(tester, find.byType(TemplateButton));
      await tap(tester, find.text('Weekly look-back'));
      await tester.enterText(boxNamed('Best moment'), 'The picnic');
      await tap(tester, find.text('Done'));
      expect((await entries()).single.notebookId, notebook.id);
    });

    testWidgets('cancelling opens nothing', (tester) async {
      await tester.pumpWidget(appWith(data));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Journal').last);
      await tap(tester, find.byType(TemplateButton));
      await tap(tester, find.text('Cancel'));
      expect(find.byType(EntryEditorPage), findsNothing);
    });
  });

  testWidgets('PN-PLT-008 a phone has a small button, and the window fits', (
    tester,
  ) async {
    useWindow(tester, const Size(360, 640));
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Journal').last);
    // The test font is too wide to check that the buttons share a line.
    expect(find.text('Templates'), findsNothing);
    expect(find.byTooltip('Templates'), findsOneWidget);
    // The window with the templates fits too, with large text.
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tap(tester, find.byType(TemplateButton));
    expect(find.text('Gratitude'), findsOneWidget);
  });

  testWidgets('PN-UI-009 what a template puts in a box is not writing, until '
      'something is added', (tester) async {
    useWindow(tester, pc);
    await openTemplate(tester, 'Guitar tabs');
    await tester.enterText(boxNamed('Intro'), 'e|--3--|');
    await tester.pump(EntryDraft.saveDelay * 2);
    await tap(tester, find.text('Done'));
    final id = (await entries()).single.id;
    expect((await data.pages.layoutOf(id)).boxes.first.text, 'e|--3--|');

    // One left as it is isn't kept.
    await tap(tester, find.byType(TemplateButton));
    await tap(tester, find.text('Guitar tabs').last);
    await tester.pump(EntryDraft.saveDelay * 2);
    await tap(tester, find.text('Done'));
    expect(await entries(), hasLength(1));
  });

  testWidgets('PN-EDT-025 an empty drawing box says what it is for', (
    tester,
  ) async {
    useWindow(tester, pc);
    await openTemplate(tester, 'Study notes');
    expect(find.text('Draw here'), findsOneWidget);
    await tester.enterText(boxNamed('Notes'), 'Cells divide');
    await tap(tester, find.text('Done'));
    final entry = (await entries()).single;
    expect(entry.moodSpot, MoodSpot.none);
    final layout = await data.pages.layoutOf(entry.id);
    expect(layout.drawings.single.strokes, isEmpty);
  });

  group('PN-JRN-012 the mood', () {
    testWidgets('is asked on the page, once, and is worth keeping', (
      tester,
    ) async {
      useWindow(tester, pc);
      await openTemplate(tester, 'How am I doing?');
      expect(find.byType(MoodPicker), findsOneWidget);
      expect(find.text('How do I feel?'), findsOneWidget);
      await tap(tester, find.byTooltip('Good'));
      await tap(tester, find.text('Done'));
      final entry = (await entries()).single;
      expect(entry.mood, Mood.good);
      expect(entry.moodSpot, MoodSpot.page);
    });

    testWidgets('is not asked where it does not belong', (tester) async {
      useWindow(tester, pc);
      await data.saveEntry(
        JournalEntry.create(title: 'Run 5 km', moodSpot: MoodSpot.none),
      );
      await tester.pumpWidget(appWith(data));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Run 5 km'));
      expect(find.byType(EntryEditorPage), findsOneWidget);
      expect(find.byType(MoodPicker), findsNothing);
    });
  });

  for (final (where, size, view) in [
    ('PC', pc, ScrapbookPage),
    ('phone', phone, ReadingColumn),
  ]) {
    testWidgets('a picture goes in the spot that waits for it, on a $where', (
      tester,
    ) async {
      useWindow(tester, size);
      pictures.willChoose(testPicture);
      await openTemplate(tester, 'Dear diary');
      expect(find.byType(view), findsOneWidget);
      await tester.ensureVisible(find.text('Add a picture'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a picture'));
      // The picture is decoded by the engine, outside the test's clock.
      for (var i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
      }
      await tester.pumpAndSettle();
      expect(find.text('Add a picture'), findsNothing);
      await tap(tester, find.text('Done'));
      final entry = (await entries()).single;
      final piece = (await data.pages.layoutOf(entry.id)).pictures.single;
      expect(await data.pages.pictureBytes(piece.pictureId!), testPicture);
    });
  }

  /// Where each box and picture is on the screen, in reading order.
  List<Rect> frames(WidgetTester tester) => [
    for (final type in [TextBoxField, PagePhoto])
      for (final element in find.byType(type).evaluate())
        tester.getRect(find.byElementPredicate((e) => e == element)),
  ];

  void expectApart(WidgetTester tester, String reason) {
    final all = frames(tester);
    expect(all.length, greaterThan(2));
    for (final (index, a) in all.indexed) {
      for (final b in all.skip(index + 1)) {
        expect(a.overlaps(b), isFalse, reason: '$reason: $a and $b');
      }
    }
  }

  testWidgets('what is written in a column on a phone makes room on the whole '
      'page later', (tester) async {
    useWindow(tester, phone);
    await openTemplate(tester, 'Weekly look-back');
    expect(find.byType(ReadingColumn), findsOneWidget);
    final long = List.filled(30, 'A line').join('\n');
    await tester.enterText(boxNamed('Best moment'), long);
    await tester.enterText(boxNamed('What I learned'), long);
    await tap(tester, find.text('Done'));

    tester.view.physicalSize = pc;
    await tester.pumpAndSettle();
    await tap(tester, find.text('Weekly look-back'));
    expect(find.byType(ScrapbookPage), findsOneWidget);
    expectApart(tester, 'after writing in the column');
    // It is kept, and opening it again moves nothing more.
    await tap(tester, find.text('Done'));
    final id = (await entries()).single.id;
    final layout = await data.pages.layoutOf(id);
    await tap(tester, find.text('Weekly look-back'));
    await tester.pump(EntryDraft.saveDelay * 2);
    await tap(tester, find.text('Done'));
    expect(await data.pages.layoutOf(id), layout);
  });
}
