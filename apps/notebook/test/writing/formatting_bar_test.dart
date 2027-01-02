import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/page_draft.dart';
import 'package:notebook/src/journal/text_box_field.dart';
import 'package:notebook/src/writing/rich_field.dart';
import 'package:notebook/src/writing/writing_controller.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;
  setUp(() => data = emptyData());

  void useWindow(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openNew(WidgetTester tester) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Journal').last);
    await tap(tester, find.text('New entry'));
  }

  Future<void> openStored(WidgetTester tester, JournalEntry entry) async {
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Journal').last);
    await tap(tester, find.text(entry.title).last);
  }

  WritingController box(WidgetTester tester, [int index = 0]) => tester
      .widgetList<RichField>(find.byType(RichField))
      .toList()[index]
      .controller;

  Future<TextFormat> savedFormat() async {
    final entry = (await data.journal.page(limit: 1)).single;
    return (await data.pages.layoutOf(entry.id)).writingFormat;
  }

  Future<void> finishSaving(WidgetTester tester) async {
    await tester.pump(PageDraft.saveDelay);
    await tester.pumpAndSettle();
  }

  /// An entry with a list to tick off.
  Future<JournalEntry> checklist() async {
    final entry = JournalEntry.create(title: 'Parts', text: 'Belt\nPlate');
    await data.saveEntry(entry);
    await data.savePageLayout(
      entry.id,
      PageLayout.plain.formatWriting(
        TextFormat(
          lines: {
            0: const LineFormat(kind: LineKind.check),
            1: const LineFormat(kind: LineKind.check),
          },
        ),
      ),
    );
    return entry;
  }

  group('PN-EDT-001 PN-EDT-002 the formatting bar', () {
    testWidgets('formats the writing, which saves itself', (tester) async {
      useWindow(tester, const Size(1300, 900));
      await openNew(tester);
      await writeIn(tester, 'Parts');
      await tap(tester, find.byTooltip('Heading'));
      box(tester).rich
          .updateSelection(const TextSelection(baseOffset: 0, extentOffset: 3));
      await tester.pump();
      await tap(tester, find.byTooltip('Italic'));
      // The cursor is still in the writing.
      expect(box(tester).focusNode.hasFocus, isTrue);
      await finishSaving(tester);
      final format = TextFormat(
        lines: {0: const LineFormat(kind: LineKind.heading2)},
        marks: [(start: 0, end: 3, mark: TextMark.italic)],
      );
      expect(await savedFormat(), format);

      // It is there again when the entry is opened.
      await tap(tester, find.text('Done'));
      await tap(tester, find.text('Parts').last);
      expect(box(tester).format, format);
      expect(written('Parts'), findsOneWidget);
    });

    testWidgets('is there for the writing, not for the title or for code', (
      tester,
    ) async {
      useWindow(tester, const Size(1300, 900));
      await openNew(tester);
      await writeIn(tester, 'Words');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bold'), findsOneWidget);

      await tap(tester, find.byType(TextField).first);
      expect(find.byTooltip('Bold'), findsNothing);

      await addFromMenu(tester, 'Text box');
      expect(find.byTooltip('Bold'), findsOneWidget);
      await tap(tester, find.byTooltip('Text box options').last);
      await tap(tester, find.text('Code').last);
      await tester.tap(find.byType(TextBoxField).last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bold'), findsNothing);
    });

    testWidgets('makes way for the drawing tools, and comes back', (
      tester,
    ) async {
      useWindow(tester, const Size(1300, 1000));
      await openNew(tester);
      await writeIn(tester, 'Words');
      await addFromMenu(tester, 'Drawing');
      expect(find.byTooltip('Bold'), findsNothing);
      expect(find.byTooltip('Eraser'), findsOneWidget);
      await tester.tap(find.byType(RichField).first);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Bold'), findsOneWidget);
      expect(find.byTooltip('Eraser'), findsNothing);
    });

    testWidgets('formats the text box being written in', (tester) async {
      useWindow(tester, const Size(1300, 1000));
      await openNew(tester);
      await writeIn(tester, 'Main');
      await addFromMenu(tester, 'Text box');
      await writeIn(tester, 'Screws');
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Bullet list'));
      await finishSaving(tester);
      final entry = (await data.journal.page(limit: 1)).single;
      final page = await data.pages.layoutOf(entry.id);
      expect(page.writingFormat, TextFormat.none);
      expect(page.boxes.single.format.lines, {
        0: const LineFormat(kind: LineKind.bullet),
      });
      await tap(tester, find.text('Done'));
    });

    testWidgets('PN-PLT-008 fits a small phone with large text', (
      tester,
    ) async {
      useWindow(tester, const Size(346, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await openNew(tester);
      await writeIn(tester, 'Words');
      // The keyboard takes half the screen. The bar stays above it.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(find.byTooltip('Bold')).dy, lessThan(341));
      await tap(tester, find.byTooltip('Quote'));
      expect(box(tester).line.kind, LineKind.quote);
    });
  });

  group('PN-EDT-002 a checklist', () {
    testWidgets('ticking an item is saved', (tester) async {
      useWindow(tester, const Size(1300, 900));
      final entry = await checklist();
      await openStored(tester, entry);
      // The box is drawn in front of its line.
      final line = tester.getRect(written('Plate'));
      await tester.tapAt(line.centerLeft - const Offset(20, 0));
      await tester.pump();
      await finishSaving(tester);
      expect((await savedFormat()).line(1).isDone, isTrue);
      expect((await savedFormat()).line(0).isDone, isFalse);
      await tap(tester, find.text('Done'));
    });

    testWidgets('only looking at it changes nothing', (tester) async {
      useWindow(tester, const Size(1300, 900));
      final entry = await checklist();
      await openStored(tester, entry);
      var changes = 0;
      data.addListener(() => changes++);
      await tester.tapAt(
        tester.getTopLeft(written('Belt')) + const Offset(8, 14),
      );
      await tester.pumpAndSettle();
      await finishSaving(tester);
      await tap(tester, find.text('Done'));
      expect(changes, 0);
    });
  });

  testWidgets('Ctrl+B and Tab work in the writing', (tester) async {
    useWindow(tester, const Size(1300, 900));
    await openNew(tester);
    await writeIn(tester, 'Item');
    box(tester).rich
        .updateSelection(const TextSelection(baseOffset: 0, extentOffset: 4));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(box(tester).marks, {TextMark.bold});
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(box(tester).line.indent, 1);
    await finishSaving(tester);
    await tap(tester, find.text('Done'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('text copied in MindScribe is pasted with its formatting', (
    tester,
  ) async {
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String;
        }
        if (call.method == 'Clipboard.hasStrings') {
          return {'value': clipboard != null};
        }
        return call.method == 'Clipboard.getData' ? {'text': clipboard} : null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    Future<void> ctrl(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
    }

    useWindow(tester, const Size(1300, 900));
    await openNew(tester);
    await writeIn(tester, 'Red');
    await ctrl(LogicalKeyboardKey.keyA);
    await ctrl(LogicalKeyboardKey.keyB);
    await ctrl(LogicalKeyboardKey.keyC);
    expect(clipboard?.trim(), 'Red');
    box(tester).writeAtEnd();
    await tester.pumpAndSettle();
    await ctrl(LogicalKeyboardKey.keyV);
    expect(box(tester).text.trimRight(), 'RedRed');
    expect(box(tester).format.marks, [(start: 0, end: 6, mark: TextMark.bold)]);

    // From another app it comes as plain text.
    clipboard = 'one\r\ntwo';
    await ctrl(LogicalKeyboardKey.keyA);
    await ctrl(LogicalKeyboardKey.keyV);
    expect(box(tester).text.trimRight(), 'one\ntwo');
    await finishSaving(tester);
    await tap(tester, find.text('Done'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
