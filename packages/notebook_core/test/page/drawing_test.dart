import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  Stroke line(List<(double, double)> points, {double width = 4}) => Stroke(
    tool: InkTool.pen,
    colour: 0xFF202020,
    width: width,
    points: [for (final (x, y) in points) InkPoint(x, y, 0.7)],
  );

  group('PN-EDT-010 PN-EDT-011 PN-EDT-012 strokes are kept as points', () {
    test('a stroke is stored and read back exactly', () {
      final stroke = InkEncoding.rounded(
        Stroke(
          tool: InkTool.highlighter,
          colour: 0x80FFEB3B,
          width: 16,
          points: const [InkPoint(1.1, 2.2, 0.3), InkPoint(300.5, 40.25, 1)],
        ),
      );
      final back = InkEncoding.decodeStroke(InkEncoding.encodeStroke(stroke));
      expect(back, stroke);
      expect(back!.tool, InkTool.highlighter);
      expect(back.points.first.pressure, closeTo(0.3, 1e-6));
    });

    test('rounding changes a point by a tiny amount at most', () {
      final rounded = InkEncoding.rounded(line([(0.1, 1234.567)]));
      expect(rounded.points.single.y, closeTo(1234.567, 1e-3));
    });

    test('a stroke that is damaged or unknown is skipped, not guessed', () {
      expect(InkEncoding.decodeStroke('nonsense'), isNull);
      expect(
        InkEncoding.decodeStroke({'points': 'AAAA', 'colour': 1, 'width': 2}),
        isNull,
      );
      expect(
        InkEncoding.decodeStroke({'points': '%%', 'colour': 1, 'width': 2}),
        isNull,
      );
      final odd = InkEncoding.encodeStroke(line([(1, 2)]))..['tool'] = 'brush';
      expect(InkEncoding.decodeStroke(odd)!.tool, InkTool.pen);
    });
  });

  group('PN-EDT-013 the eraser removes whole strokes', () {
    test('a stroke is hit near its line, not far from it', () {
      final stroke = line([(0, 0), (100, 0)]);
      expect(stroke.passesNear(50, 5, 4), isTrue);
      expect(stroke.passesNear(50, 20, 4), isFalse);
      // Past the end.
      expect(stroke.passesNear(110, 0, 4), isFalse);
      expect(line([(10, 10)]).passesNear(12, 10, 1), isTrue);
    });
  });

  group('PN-EDT-025 a drawing box', () {
    test('is added below everything, as wide as the writing', () {
      final layout = PageLayout.plain
          .withPicture(
            Picture(
              id: EntityId.generate(),
              mediaType: 'image/png',
              width: 400,
              height: 400,
            ),
            textBottom: 100,
          )
          .withDrawingBox(textBottom: 100);
      final drawing = layout.drawings.single;
      expect(
        drawing.placement.y,
        greaterThan(layout.pictures.single.placement.bottom),
      );
      expect(drawing.placement.width, layout.writing!.width);
      expect(drawing.placement.height, PageLayout.newDrawingHeight);
      expect(layout.readingOrder.last, drawing.id);
      expect(drawing.placement.z, greaterThan(layout.writing!.z));
    });

    test('made bigger, gives more room; it never hides the drawing', () {
      final box = DrawingBox(
        id: EntityId.generate(),
        placement: const Placement(x: 40, y: 0, width: 300, height: 200),
        strokes: [
          line([(10, 10), (250, 150)]),
        ],
      );
      final bigger = box.resizeBy(100, 50);
      expect((bigger.placement.width, bigger.placement.height), (400, 250));
      // The strokes are where they were.
      expect(bigger.strokes, box.strokes);

      final smaller = box.resizeBy(-290, -190);
      final (width, height) = box.smallestSize;
      expect(
        (smaller.placement.width, smaller.placement.height),
        (width, height),
      );
      expect(width, greaterThan(250));
      expect(height, greaterThan(150));
    });

    test('is never made smaller than its labels reach', () {
      final box = DrawingBox(
        id: EntityId.generate(),
        placement: const Placement(x: 0, y: 0, width: 300, height: 200),
      );
      final small = box
          .resizeBy(-1000, -1000, labelsRight: 120, labelsBottom: 90)
          .placement;
      expect((small.width, small.height), (120, 90));
    });

    test('an empty box can be made as small as any box', () {
      final box = DrawingBox(
        id: EntityId.generate(),
        placement: const Placement(x: 0, y: 0, width: 300, height: 200),
      );
      final small = box.resizeBy(-1000, -1000).placement;
      expect(
        (small.width, small.height),
        (Placement.minSize, Placement.minSize),
      );
    });

    test('moves, stacks, and comes back with Undo in its place', () {
      final layout = PageLayout.plain
          .withDrawingBox(textBottom: 0)
          .withTextBox(textBottom: 0);
      final drawing = layout.drawings.single;
      final back = layout.sendToBack(drawing.id);
      expect(back.drawings.single.placement.z, lessThan(back.writing!.z));

      final removed = layout.removeDrawing(drawing.id);
      expect(removed.drawings, isEmpty);
      expect(removed.readingOrder, hasLength(2));
      expect(removed.restoreDrawing(drawing).readingOrder, layout.readingOrder);
    });

    test('moves down when a box above it grows', () {
      final layout = PageLayout.plain.withDrawingBox(textBottom: 200);
      final top = layout.drawings.single.placement.y;
      final grown = layout.makeRoomBelow(
        left: 40,
        right: 760,
        top: 24,
        oldBottom: 200,
        newBottom: 400,
      );
      expect(grown.drawings.single.placement.y, greaterThan(top));
    });
  });
}
