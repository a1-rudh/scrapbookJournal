import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  final picture = EntityId.generate();
  final box = TextBox(
    id: EntityId.generate(),
    text: 'Long writing',
    style: const BoxStyle(
      look: BoxLook.sticky,
      label: 'Ideas',
      colour: BoxColour.blue,
      prompt: 'What now?',
    ),
    placement: const Placement(x: 40, y: 1072, width: 340, height: 500, z: 1),
  );
  final piece = PicturePiece(
    id: EntityId.generate(),
    pictureId: picture,
    aspectRatio: 1,
    placement: const Placement(x: 420, y: 1100, width: 200, height: 200, z: 2),
  );
  final drawing = DrawingBox(
    id: EntityId.generate(),
    placement: const Placement(x: 40, y: 1620, width: 720, height: 280, z: 3),
    strokes: const [
      Stroke(
        tool: InkTool.pen,
        colour: 0xFF000000,
        width: 2,
        points: [InkPoint(1, 1), InkPoint(5, 5)],
      ),
    ],
    labels: [DrawingLabel(id: EntityId.generate(), x: 1, y: 2, text: 'here')],
  );
  final page = PageLayout(
    writing: const Placement(x: 40, y: 24, width: 720, height: 1000),
    writingStyle: const BoxStyle(label: 'Main'),
    boxes: [box],
    pictures: [piece],
    drawings: [drawing],
    order: [drawing.id, box.id, piece.id],
  );

  Set<EntityId> ids(PageLayout page) => {
    ...page.readingOrder.nonNulls,
    for (final drawing in page.drawings)
      for (final label in drawing.labels) label.id,
  };

  OwnTemplate make({required bool keepContent, PageLayout? from}) =>
      OwnTemplate.fromPage(
        name: ' My page ',
        page: from ?? page,
        text: 'My writing',
        keepContent: keepContent,
        moodSpot: MoodSpot.none,
      );

  group('PN-UI-009 a template from a page', () {
    test('can keep all that is on it', () {
      final template = make(keepContent: true);
      expect(template.name, 'My page');
      expect(template.startText, 'My writing');
      expect(template.moodSpot, MoodSpot.none);
      final copy = template.newPage();
      expect(copy.boxes.single.text, 'Long writing');
      expect(copy.boxes.single.style, box.style);
      expect(copy.boxes.single.placement, box.placement);
      expect(copy.pictures.single.pictureId, picture);
      expect(copy.drawings.single.strokes, drawing.strokes);
      expect(copy.drawings.single.labels.single.text, 'here');
      // Read in the same order.
      expect(copy.readingOrder, [
        null,
        copy.drawings.single.id,
        copy.boxes.single.id,
        copy.pictures.single.id,
      ]);
    });

    test('can keep only the empty boxes, and closes the gaps', () {
      final template = make(keepContent: false);
      expect(template.startText, isEmpty);
      final empty = template.newPage();
      expect(empty.writingStyle.label, 'Main');
      expect(empty.boxes.single.text, isEmpty);
      expect(empty.boxes.single.style, box.style);
      expect(empty.pictures.single.isSpot, isTrue);
      expect(empty.drawings.single.strokes, isEmpty);
      expect(empty.drawings.single.labels, isEmpty);

      final writing = empty.writing!;
      final first = empty.boxes.single.placement;
      final spot = empty.pictures.single.placement;
      final last = empty.drawings.single.placement;
      expect(writing.height, lessThan(300));
      // The gaps are as they were, and so is the box next to the picture.
      expect(first.y - writing.bottom, closeTo(48, 0.001));
      expect(spot.y - first.y, closeTo(28, 0.001));
      expect((spot.width, spot.height), (200, 200));
      expect(last.y - spot.bottom, closeTo(48, 0.001));
    });

    test('never makes boxes cover each other when a height is not known', () {
      final unknown = PageLayout(
        writing: const Placement(x: 40, y: 24, width: 720, height: 0),
        boxes: [box],
      );
      final empty = make(keepContent: false, from: unknown).newPage();
      expect(empty.writing!.y, 24);
      expect(empty.boxes.single.placement.y, 1072);
    });

    test('of a plain page always keeps the writing', () {
      final template = make(keepContent: false, from: PageLayout.plain);
      expect(template.startText, 'My writing');
      expect(template.newPage(), PageLayout.plain);
    });

    test('PN-DAT-027 shares no ids with the page or its entries', () {
      final template = make(keepContent: true);
      final all = [
        ids(page),
        ids(template.page),
        ids(template.newPage()),
        ids(template.newPage()),
      ];
      expect(all.first, hasLength(4));
      expect(all.expand((each) => each).toSet(), hasLength(16));
    });

    test('can take the place of another, and be renamed', () {
      final old = make(keepContent: true);
      final next = OwnTemplate.fromPage(
        name: 'my PAGE',
        page: PageLayout.plain,
        text: 'New',
        keepContent: true,
        replacing: old,
      );
      expect((next.id, next.createdAt), (old.id, old.createdAt));
      expect(next.startText, 'New');
      final renamed = old.rename('Other');
      expect((renamed.id, renamed.name), (old.id, 'Other'));
      expect(renamed.page, old.page);
      expect(old.isNamed(' my page'), isTrue);
      expect(renamed.isNamed('My page'), isFalse);
      expect(() => old.rename(' '), throwsArgumentError);
    });
  });
}
