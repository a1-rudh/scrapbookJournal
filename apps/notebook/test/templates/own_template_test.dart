import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/entry_draft.dart';
import 'package:notebook/src/journal/entry_editor_page.dart';
import 'package:notebook/src/journal/text_box_field.dart';
import 'package:notebook/src/templates/template_picker.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openJournal(
    WidgetTester tester, [
    Size size = const Size(1300, 1000),
  ]) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Journal').last);
  }

  /// Saves the open page as a template called [name].
  Future<void> saveAs(
    WidgetTester tester,
    String name, {
    bool keep = false,
    String action = 'Save',
  }) async {
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Save as template\u2026'));
    await tester.enterText(find.widgetWithText(TextField, 'Name'), name);
    await tester.pumpAndSettle();
    if (keep) await tap(tester, find.byType(Switch));
    await tap(tester, find.text(action));
  }

  Finder boxNamed(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (widget) => widget is TextBoxField && widget.style.label == label,
    ),
    matching: find.byType(TextField),
  );

  Future<List<JournalEntry>> entries() => data.journal.page(limit: 10);
  Future<List<OwnTemplate>> own() => data.templates.list();

  /// An entry with a named box, both with writing.
  Future<JournalEntry> storePage() async {
    final entry = JournalEntry.create(title: 'Monday', text: 'Main writing');
    await data.saveEntry(entry);
    final plain = PageLayout.plain.withTextBox(textBottom: 200);
    await data.savePageLayout(
      entry.id,
      plain.updateBox(
        plain.boxes.single
            .withText('Box writing')
            .withStyle(
              const BoxStyle(look: BoxLook.sticky, label: 'Highlights'),
            ),
      ),
    );
    return entry;
  }

  group('PN-UI-009 a page saved as a template', () {
    testWidgets('gives new entries its empty boxes', (tester) async {
      final entry = await storePage();
      final before = await data.pages.layoutOf(entry.id);
      await openJournal(tester);
      await tap(tester, find.text('Monday'));
      await saveAs(tester, 'My day');
      expect(find.text('"My day" is now under Templates'), findsOneWidget);
      await tap(tester, find.text('Done'));
      // The page itself is as it was.
      expect(await data.pages.layoutOf(entry.id), before);

      await tap(tester, find.byType(TemplateButton));
      await tap(tester, find.text('My day'));
      expect(find.byType(EntryEditorPage), findsOneWidget);
      expect(find.text('Highlights'), findsOneWidget);
      expect(find.text('Box writing'), findsNothing);
      expect(find.text('Main writing'), findsNothing);
      await tester.enterText(boxNamed('Highlights'), 'Sunshine');
      await tap(tester, find.text('Done'));
      final made = (await entries()).firstWhere((e) => e.id != entry.id);
      expect(made.title, 'My day');
      final layout = await data.pages.layoutOf(made.id);
      expect(layout.boxes.single.text, 'Sunshine');
      expect(layout.boxes.single.id, isNot(before.boxes.single.id));
      // The template isn't changed by it.
      expect((await own()).single.page.boxes.single.text, isEmpty);
    });

    testWidgets('can keep the writing, which alone is not worth saving', (
      tester,
    ) async {
      await storePage();
      await openJournal(tester);
      await tap(tester, find.text('Monday'));
      await saveAs(tester, 'My day', keep: true);
      await tap(tester, find.text('Done'));

      await tap(tester, find.byType(TemplateButton));
      await tap(tester, find.text('My day'));
      expect(find.text('Main writing'), findsOneWidget);
      expect(find.text('Box writing'), findsOneWidget);
      await tester.pump(EntryDraft.saveDelay * 2);
      await tap(tester, find.text('Done'));
      expect(await entries(), hasLength(1), reason: 'nothing was added');

      await tap(tester, find.byType(TemplateButton));
      await tap(tester, find.text('My day'));
      await tester.enterText(boxNamed('Highlights'), 'Box writing, and more');
      await tap(tester, find.text('Done'));
      final made = (await entries()).firstWhere((e) => e.title == 'My day');
      expect(made.text, 'Main writing');
    });

    testWidgets('can have only empty boxes, and be a plain page', (
      tester,
    ) async {
      await openJournal(tester);
      await tap(tester, find.text('New entry'));
      expect(find.byTooltip('More'), findsNothing);
      await addFromMenu(tester, 'Text box');
      await saveAs(tester, 'Two boxes');
      await tap(tester, find.text('Done'));
      expect(await entries(), isEmpty);
      expect((await own()).single.page.boxes, hasLength(1));

      await data.saveEntry(JournalEntry.create(title: 'Letter', text: 'Dear'));
      await tester.pumpAndSettle();
      await tap(tester, find.text('Letter'));
      await tap(tester, find.byTooltip('More'));
      await tap(tester, find.text('Save as template\u2026'));
      // There is nothing to choose: its writing is all it has.
      expect(find.byType(Switch), findsNothing);
      await tap(tester, find.text('Save'));
      final letter = (await own()).firstWhere((t) => t.name == 'Letter');
      expect((letter.startText, letter.page), ('Dear', PageLayout.plain));
    });

    testWidgets('has no gap where long writing was', (tester) async {
      final entry = await storePage();
      final long = List.filled(30, 'A line').join('\n');
      await data.saveEntry(entry.edit(text: long));
      await openJournal(tester);
      await tap(tester, find.text('Monday'));
      // Its height was never stored, only measured.
      expect((await data.pages.layoutOf(entry.id)).writing!.height, 0);
      await saveAs(tester, 'My day');
      final page = (await own()).single.page;
      final gap = page.boxes.single.placement.y - page.writing!.bottom;
      expect(page.writing!.height, lessThan(250));
      expect(gap, inInclusiveRange(0, 60));
    });

    testWidgets('replaces the one with the same name', (tester) async {
      await storePage();
      await openJournal(tester);
      await tap(tester, find.text('Monday'));
      await saveAs(tester, 'My day');
      final first = (await own()).single;
      await saveAs(tester, 'my DAY', keep: true, action: 'Replace');
      final second = (await own()).single;
      expect((second.id, second.name), (first.id, 'my DAY'));
      expect(second.startText, 'Main writing');
    });
  });

  testWidgets('PN-UI-009 a template can be renamed, deleted and brought back', (
    tester,
  ) async {
    await data.saveTemplate(
      OwnTemplate.fromPage(
        name: 'Mine',
        page: PageLayout.plain,
        text: 'Hello',
        keepContent: true,
      ),
    );
    await openJournal(tester);
    await tap(tester, find.byType(TemplateButton));
    await tap(tester, find.byTooltip('Options for Mine'));
    await tap(tester, find.text('Rename'));
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Yours');
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Rename'));
    expect(find.text('Yours'), findsOneWidget);

    await tap(tester, find.byTooltip('Options for Yours'));
    await tap(tester, find.text('Move to trash'));
    expect(find.byTooltip('Options for Yours'), findsNothing);
    expect(await own(), isEmpty);
    await tap(tester, find.text('Undo'));
    expect(find.byTooltip('Options for Yours'), findsOneWidget);
    await tap(tester, find.byTooltip('Options for Yours'));
    await tap(tester, find.text('Move to trash'));
    await tap(tester, find.text('Cancel'));

    await tap(tester, find.text('Notebooks').last);
    await tap(tester, find.textContaining('Trash ('));
    expect(find.text('Yours'), findsOneWidget);
    expect(find.textContaining('Template'), findsOneWidget);
    await tap(tester, find.text('Restore'));
    expect((await own()).single.name, 'Yours');
  });

  testWidgets('PN-PLT-008 saving fits on a small phone with large text', (
    tester,
  ) async {
    await storePage();
    await openJournal(tester, const Size(346, 640));
    await tap(tester, find.text('Monday'));
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await saveAs(tester, 'My day');
    await saveAs(tester, 'My day', keep: true, action: 'Replace');
    await tap(tester, find.text('Done'));
    await tap(tester, find.byType(TemplateButton));
    await tap(tester, find.text('My day'));
    expect(find.text('Box writing'), findsOneWidget);
  });
}
