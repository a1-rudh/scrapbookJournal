import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook/src/data/app_data.dart';
import 'package:notebook/src/journal/drawing_canvas.dart';
import 'package:notebook/src/journal/drawing_toolbar.dart';
import 'package:notebook/src/journal/entry_draft.dart';
import 'package:notebook/src/journal/reading_column.dart';
import 'package:notebook/src/journal/scrapbook_page.dart';
import 'package:notebook_core/notebook_core.dart';

import '../test_data.dart';

void main() {
  late AppData data;

  setUp(() => data = emptyData());

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.tap(find.text(text).last);
    await tester.pumpAndSettle();
  }

  Future<void> tapTool(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.byTooltip(name));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(name));
    await tester.pumpAndSettle();
  }

  /// Opens a new entry with one empty drawing box, scrolled into view.
  Future<void> openDrawing(
    WidgetTester tester, {
    Size size = const Size(1000, 900),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(appWith(data));
    await tester.pumpAndSettle();
    await tapText(tester, 'Journal');
    await tapText(tester, 'New entry');
    await addFromMenu(tester, 'Drawing');
  }

  DrawingBox drawing(WidgetTester tester) =>
      tester.widget<DrawingCanvas>(find.byType(DrawingCanvas)).drawing;

  /// Draws from [from] to [to], measured from the box's top left on screen.
  Future<void> draw(
    WidgetTester tester,
    Offset from,
    Offset to, {
    PointerDeviceKind kind = PointerDeviceKind.stylus,
  }) async {
    final corner = tester.getTopLeft(find.byType(DrawingCanvas));
    final pointer = await tester.startGesture(corner + from, kind: kind);
    for (var i = 1; i <= 5; i++) {
      await pointer.moveTo(corner + Offset.lerp(from, to, i / 5)!);
    }
    await pointer.up();
    await tester.pumpAndSettle();
  }

  group('PN-EDT-015 PN-EDT-026 what draws', () {
    testWidgets('a stylus draws; a finger or mouse does not', (tester) async {
      await openDrawing(tester);
      const from = Offset(20, 20), to = Offset(120, 60);
      await draw(tester, from, to, kind: PointerDeviceKind.touch);
      await draw(tester, from, to, kind: PointerDeviceKind.mouse);
      expect(drawing(tester).strokes, isEmpty);

      await draw(tester, from, to);
      final stroke = drawing(tester).strokes.single;
      expect(stroke.points.first.x, closeTo(20, 0.01));
      expect(stroke.points.last.y, closeTo(60, 0.01));
    });

    testWidgets('the switch lets a finger draw without scrolling the page', (
      tester,
    ) async {
      await openDrawing(tester);
      await tapTool(tester, 'Draw with finger or mouse');
      final before = tester.getTopLeft(find.byType(DrawingCanvas));
      await draw(
        tester,
        const Offset(50, 200),
        const Offset(50, 20),
        kind: PointerDeviceKind.touch,
      );
      expect(drawing(tester).strokes, hasLength(1));
      expect(tester.getTopLeft(find.byType(DrawingCanvas)), before);
    });

    testWidgets('PN-EDT-012 a stroke keeps how hard it was pressed', (
      tester,
    ) async {
      await openDrawing(tester);
      final corner = tester.getTopLeft(find.byType(DrawingCanvas));
      final pointer = TestPointer(7, PointerDeviceKind.stylus);
      PointerEvent pressed(PointerEvent event, double pressure) =>
          event.copyWith(pressure: pressure, pressureMin: 0, pressureMax: 1);
      await tester.sendEventToBinding(
        pressed(pointer.down(corner + const Offset(40, 40)), 0.25),
      );
      await tester.sendEventToBinding(
        pressed(pointer.move(corner + const Offset(90, 40)), 0.75),
      );
      await tester.sendEventToBinding(pointer.up());
      await tester.pumpAndSettle();
      expect(
        [for (final p in drawing(tester).strokes.single.points) p.pressure],
        [0.25, 0.75],
      );
    });

    testWidgets('a touch the device takes back leaves no line', (tester) async {
      await openDrawing(tester);
      final corner = tester.getTopLeft(find.byType(DrawingCanvas));
      final pointer = await tester.startGesture(
        corner + const Offset(20, 20),
        kind: PointerDeviceKind.stylus,
      );
      await pointer.moveTo(corner + const Offset(80, 80));
      await pointer.cancel();
      await tester.pumpAndSettle();
      expect(drawing(tester).strokes, isEmpty);
    });

    testWidgets('a line stays inside the box', (tester) async {
      await openDrawing(tester);
      await draw(tester, const Offset(20, 20), const Offset(-30, 100));
      expect(drawing(tester).strokes.single.points.last.x, 0);
    });
  });

  testWidgets('PN-EDT-010 what is drawn can be seen', (tester) async {
    await openDrawing(tester);
    await draw(tester, const Offset(20, 50), const Offset(220, 50));
    // Ink over the paper, not under it.
    final boundary = find
        .ancestor(
          of: find.byType(DrawingCanvas),
          matching: find.byType(RepaintBoundary),
        )
        .first;
    final box = tester.getRect(find.byType(DrawingCanvas));
    final offset = box.topLeft - tester.getTopLeft(boundary);
    final colour = await tester.runAsync(() async {
      final image = await captureImage(boundary.evaluate().single);
      final bytes = (await image.toByteData())!;
      final x = (offset.dx + 100).round(), y = (offset.dy + 50).round();
      final at = (y * image.width + x) * 4;
      image.dispose();
      return bytes.getUint8(at);
    });
    expect(colour, lessThan(80));
  });

  group('PN-EDT-027 PN-EDT-028 the tools', () {
    testWidgets('the highlighter is wide and see-through, in its colour', (
      tester,
    ) async {
      await openDrawing(tester);
      await tapTool(tester, 'Red');
      await draw(tester, const Offset(20, 20), const Offset(90, 20));
      await tapTool(tester, 'Highlighter');
      await tapTool(tester, 'Yellow');
      await tapTool(tester, 'Thick');
      await draw(tester, const Offset(20, 60), const Offset(90, 60));
      final [pen, highlighter] = drawing(tester).strokes;
      expect((pen.tool, pen.colour), (InkTool.pen, 0xFFD32F2F));
      expect(highlighter.tool, InkTool.highlighter);
      expect(highlighter.colour >>> 24, lessThan(128));
      expect(highlighter.colour & 0xFFFFFF, 0xFBC02D);
      expect(highlighter.width, greaterThan(pen.width * 3));
    });

    testWidgets('any colour can be chosen by its code', (tester) async {
      await openDrawing(tester);
      await tapTool(tester, 'Choose a colour');
      await tester.enterText(find.byType(TextField).last, '12ab9f');
      await tester.pump();
      await tapText(tester, 'Use');
      await draw(tester, const Offset(20, 20), const Offset(90, 20));
      expect(drawing(tester).strokes.single.colour, 0xFF12AB9F);
    });

    testWidgets('PN-EDT-013 one rub takes whole lines, and is one Undo', (
      tester,
    ) async {
      await openDrawing(tester);
      await draw(tester, const Offset(20, 20), const Offset(200, 20));
      await draw(tester, const Offset(20, 60), const Offset(200, 60));
      await draw(tester, const Offset(20, 200), const Offset(200, 200));
      final all = drawing(tester).strokes;

      await tapTool(tester, 'Eraser');
      await draw(tester, const Offset(100, 5), const Offset(100, 80));
      expect(drawing(tester).strokes, [all.last]);

      await tapTool(tester, 'Undo');
      expect(drawing(tester).strokes, all);
      await tapTool(tester, 'Undo');
      expect(drawing(tester).strokes, all.sublist(0, 2));
      await tapTool(tester, 'Redo');
      expect(drawing(tester).strokes, all);
    });
  });

  group('PN-EDT-029 labels', () {
    Future<void> tapAt(WidgetTester tester, Offset at) async {
      await tester.tapAt(
        tester.getTopLeft(find.byType(DrawingCanvas)) + at,
        kind: PointerDeviceKind.stylus,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('are written, moved, changed and removed', (tester) async {
      await openDrawing(tester);
      await tapTool(tester, 'Label');
      await tapAt(tester, const Offset(100, 80));
      await tester.enterText(find.byType(TextField).last, 'Heart');
      await tapText(tester, 'Save');
      expect(find.text('Heart'), findsOneWidget);
      var label = drawing(tester).labels.single;
      expect((label.x, label.y, label.text), (100, 80, 'Heart'));

      await draw(tester, const Offset(105, 85), const Offset(205, 135));
      label = drawing(tester).labels.single;
      expect((label.x, label.y), (200, 130));

      await tapAt(tester, const Offset(205, 135));
      await tester.enterText(find.byType(TextField).last, 'Lungs');
      await tapText(tester, 'Save');
      expect(drawing(tester).labels.single.text, 'Lungs');

      await tapAt(tester, const Offset(205, 135));
      await tapText(tester, 'Remove label');
      expect(drawing(tester).labels, isEmpty);
      await tapTool(tester, 'Undo');
      expect(find.text('Lungs'), findsOneWidget);
    });
  });

  group('PN-EDT-025 a drawing box', () {
    testWidgets('is saved with its entry, even with nothing else in it', (
      tester,
    ) async {
      await openDrawing(tester);
      await draw(tester, const Offset(20, 20), const Offset(90, 90));
      final drawn = drawing(tester);
      await tester.pump(EntryDraft.saveDelay);
      await tester.pumpAndSettle();
      final entry = (await data.journal.page(limit: 10)).single;
      final layout = await data.pages.layoutOf(entry.id);
      expect(layout.drawings.single, drawn);
    });

    testWidgets('gets bigger without changing the drawing', (tester) async {
      await openDrawing(tester);
      await draw(tester, const Offset(20, 20), const Offset(200, 150));
      final before = drawing(tester);
      await tester.ensureVisible(find.byTooltip('Resize drawing'));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byTooltip('Resize drawing'),
        const Offset(-100, 60),
      );
      await tester.pumpAndSettle();
      final after = drawing(tester);
      expect(after.placement.width, lessThan(before.placement.width));
      expect(after.placement.height, greaterThan(before.placement.height));
      expect(after.strokes, before.strokes);
    });

    testWidgets('can be removed, and put back with Undo', (tester) async {
      await openDrawing(tester);
      await draw(tester, const Offset(20, 20), const Offset(90, 90));
      final before = drawing(tester);
      await tester.ensureVisible(find.byTooltip('Drawing options'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Drawing options'));
      await tester.pumpAndSettle();
      await tapText(tester, 'Remove drawing');
      expect(find.byType(DrawingCanvas), findsNothing);
      expect(find.byType(DrawingToolbar), findsNothing);
      await tapText(tester, 'Undo');
      expect(drawing(tester), before);
    });

    testWidgets('double-tapping it adds no text box', (tester) async {
      await openDrawing(tester);
      final centre = tester.getCenter(find.byType(DrawingCanvas));
      await tester.tapAt(centre);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(centre);
      await tester.pumpAndSettle();
      final page = tester.widget<ScrapbookPage>(find.byType(ScrapbookPage));
      expect(page.draft.layout.boxes, isEmpty);
    });
  });

  testWidgets('PN-EDT-019 it can be drawn in from the phone column, in place', (
    tester,
  ) async {
    await openDrawing(tester, size: const Size(360, 720));
    expect(find.byType(ReadingColumn), findsOneWidget);
    expect(tester.takeException(), isNull);
    final shown = tester.getRect(find.byType(DrawingCanvas));
    expect(shown.width, lessThan(360));
    final scale = shown.width / drawing(tester).placement.width;
    await draw(tester, const Offset(30, 30), const Offset(150, 60));
    final last = drawing(tester).strokes.single.points.last;
    // Shrunk on the screen, but kept in the box's own units.
    expect(last.x, closeTo(150 / scale, 0.5));
    expect(last.y, closeTo(60 / scale, 0.5));
  });
}
