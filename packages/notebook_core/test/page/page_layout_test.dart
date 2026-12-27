import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  Picture picture({int width = 1200, int height = 800}) => Picture(
    id: EntityId.generate(),
    mediaType: 'image/jpeg',
    width: width,
    height: height,
  );

  group('PN-EDT-007 adding a picture makes a scrapbook page', () {
    test('a plain page gets a writing box and the picture below it', () {
      final layout = PageLayout.plain.withPicture(picture(), textBottom: 300);
      expect(layout.isScrapbook, isTrue);
      final writing = layout.writing!;
      final piece = layout.pictures.single.placement;
      expect(piece.y, greaterThan(300));
      expect(piece.width, PageLayout.newPictureWidth);
      // The picture keeps its shape.
      expect(piece.width / piece.height, closeTo(1.5, 1e-9));
      expect(piece.z, greaterThan(writing.z));
    });

    test('a small picture keeps its own size', () {
      final layout = PageLayout.plain.withPicture(
        picture(width: 100, height: 50),
        textBottom: 0,
      );
      expect(layout.pictures.single.placement.width, 100);
    });

    test('the next picture goes below the last', () {
      final first = PageLayout.plain.withPicture(picture(), textBottom: 100);
      final second = first.withPicture(picture(), textBottom: 100);
      expect(
        second.pictures.last.placement.y,
        greaterThan(first.pictures.single.placement.bottom),
      );
    });

    test('the same picture twice is two pieces (PN-DAT-022)', () {
      final shared = picture();
      final layout = PageLayout.plain
          .withPicture(shared, textBottom: 0)
          .withPicture(shared, textBottom: 0);
      expect(layout.pictures.map((piece) => piece.pictureId).toSet(), {
        shared.id,
      });
      expect(layout.pictures.map((piece) => piece.id).toSet(), hasLength(2));
    });
  });

  group('PN-EDT-008 moving and resizing boxes', () {
    test('a box stays on the page', () {
      const box = Placement(x: 100, y: 100, width: 200, height: 100);
      final left = box.moveBy(-500, -500);
      expect((left.x, left.y), (0, 0));
      final right = box.moveBy(5000, 50);
      expect(right.x, Placement.pageWidth - 200);
      expect(right.y, 150);
    });

    test('a picture keeps its shape when resized', () {
      const box = Placement(x: 0, y: 0, width: 300, height: 200);
      final bigger = box.resizeTo(450, aspectRatio: 1.5);
      expect((bigger.width, bigger.height), (450, 300));
      final tiny = box.resizeTo(1, aspectRatio: 1.5);
      expect(tiny.width, Placement.minSize);
      final wide = box.resizeTo(5000, aspectRatio: 1.5);
      expect(wide.width, Placement.pageWidth);
    });
  });

  group('PN-EDT-009 stacking order', () {
    test('front and back', () {
      var layout = PageLayout.plain
          .withPicture(picture(), textBottom: 0)
          .withPicture(picture(), textBottom: 0);
      final [first, second] = layout.pictures;
      layout = layout.bringToFront(first.id);
      int z(EntityId id) =>
          layout.pictures.singleWhere((piece) => piece.id == id).placement.z;
      expect(z(first.id), greaterThan(z(second.id)));
      expect(z(first.id), greaterThan(layout.writing!.z));

      layout = layout.sendToBack(null);
      expect(layout.writing!.z, lessThan(z(second.id)));
    });

    test('a plain page has nothing to stack', () {
      expect(PageLayout.plain.bringToFront(null), PageLayout.plain);
    });
  });

  group('PN-EDT-007 text boxes', () {
    test('a box goes below everything, as wide as the writing', () {
      final layout = PageLayout.plain
          .withPicture(picture(), textBottom: 100)
          .withTextBox(textBottom: 100);
      expect(layout.isScrapbook, isTrue);
      final box = layout.boxes.single;
      expect(
        box.placement.y,
        greaterThan(layout.pictures.single.placement.bottom),
      );
      expect(box.placement.width, layout.writing!.width);
      expect(box.placement.height, 0, reason: 'it grows with its text');
      expect(box.text, '');
      expect(box.style, const BoxStyle());
      expect(box.placement.z, greaterThan(layout.pictures.single.placement.z));
    });

    test('a box added by double-tapping starts where it was tapped', () {
      final layout = PageLayout.plain.withTextBox(
        textBottom: 0,
        at: (x: 700, y: 500),
      );
      final box = layout.boxes.single.placement;
      expect(box.width, PageLayout.newBoxWidth);
      // Kept on the page.
      expect(
        (box.x, box.y),
        (Placement.pageWidth - PageLayout.newBoxWidth, 500),
      );
    });

    test('text, look and name change; the rest stays', () {
      var layout = PageLayout.plain.withTextBox(textBottom: 0);
      final box = layout.boxes.single;
      layout = layout.updateBox(
        box
            .withText('print(1)')
            .withStyle(
              const BoxStyle().withLook(BoxLook.code).withLabel(' Python '),
            ),
      );
      final changed = layout.boxes.single;
      expect(changed.text, 'print(1)');
      expect(
        changed.style,
        const BoxStyle(look: BoxLook.code, label: 'Python'),
      );
      expect((changed.id, changed.placement), (box.id, box.placement));

      layout = layout.styleWriting(const BoxStyle(look: BoxLook.sticky));
      expect(layout.writingStyle.look, BoxLook.sticky);
    });

    test('PN-EDT-023 PN-EDT-024 colour and language stay with the look', () {
      final style = const BoxStyle()
          .withColour(BoxColour.blue)
          .withLanguage(CodeLanguage.python)
          .withLook(BoxLook.code)
          .withLabel('Script');
      expect(
        style,
        const BoxStyle(
          look: BoxLook.code,
          label: 'Script',
          colour: BoxColour.blue,
          language: CodeLanguage.python,
        ),
      );
      expect(style.withColour(null).colour, isNull);
      expect(style.withLanguage(null).language, isNull);
      expect(style.withLook(BoxLook.plain).language, CodeLanguage.python);
    });

    test('a box can be stacked, removed and put back', () {
      var layout = PageLayout.plain
          .withTextBox(textBottom: 0)
          .withPicture(picture(), textBottom: 0);
      final box = layout.boxes.single;
      layout = layout.bringToFront(box.id);
      expect(
        layout.boxes.single.placement.z,
        greaterThan(layout.pictures.single.placement.z),
      );
      final without = layout.removeBox(box.id);
      expect(without.boxes, isEmpty);
      expect(without.restoreBox(layout.boxes.single), layout);
    });

    test('BoxLook names are stored and never change', () {
      expect(BoxLook.values.map((look) => look.name), [
        'lined',
        'plain',
        'code',
        'sticky',
      ]);
    });
  });

  group('PN-EDT-007 a growing box never covers what is below it', () {
    // The writing at y 24 with its bottom at 200, a full-width box 48 below
    // it, a small box beside the writing on the right, and a picture under
    // the full-width box.
    PageLayout page() => PageLayout.plain
        .withTextBox(textBottom: 200)
        .withTextBox(textBottom: 0, at: (x: 500, y: 100))
        .withPicture(picture(), textBottom: 400);

    test('what lies below moves down, and what lies below that too', () {
      final before = page();
      final writing = before.writing!;
      expect(before.boxes[0].placement.y, 248);
      final after = before.makeRoomBelow(
        left: writing.x,
        right: writing.x + writing.width,
        top: writing.y,
        oldBottom: 200,
        newBottom: 230,
      );
      expect(after.writing, writing);
      expect(after.boxes[0].placement.y, 278);
      expect(
        after.pictures.single.placement.y,
        before.pictures.single.placement.y + 30,
      );
      // The small box starts beside the writing, so it stays.
      expect(after.boxes[1], before.boxes[1]);
    });

    test('typing and deleting a line does not move things further', () {
      final writing = page().writing!;
      PageLayout grow(PageLayout layout, double from, double to) =>
          layout.makeRoomBelow(
            left: writing.x,
            right: writing.x + writing.width,
            top: writing.y,
            oldBottom: from,
            newBottom: to,
          );
      var layout = grow(page(), 200, 230);
      layout = grow(layout, 230, 200);
      layout = grow(layout, 200, 230);
      expect(layout.boxes[0].placement.y, 278);
    });

    test('things to the side stay', () {
      final before = page();
      final small = before.boxes[1].placement;
      final after = before.makeRoomBelow(
        left: small.x,
        right: small.x + small.width,
        top: small.y,
        oldBottom: 220,
        newBottom: 250,
      );
      // The full-width box below it moves, and so does the picture under it.
      expect(after.boxes[0].placement.y, before.boxes[0].placement.y + 30);
      expect(
        after.pictures.single.placement.y,
        before.pictures.single.placement.y + 30,
      );
      expect(after.writing, before.writing);
    });

    test('a box that slipped under the bottom of the box gets clear', () {
      final before = page();
      final writing = before.writing!;
      // The writing already reaches 10 into the box below it.
      final after = before.makeRoomBelow(
        left: writing.x,
        right: writing.x + writing.width,
        top: writing.y,
        oldBottom: 258,
        newBottom: 288,
      );
      expect(after.boxes[0].placement.y, 288 + 48);
      expect(after.boxes[1], before.boxes[1]);
    });

    test('nothing moves when nothing is below, or there is room', () {
      final before = page();
      PageLayout grow(double from, double to) => before.makeRoomBelow(
        left: 0,
        right: 800,
        top: 0,
        oldBottom: from,
        newBottom: to,
      );
      expect(grow(5000, 5100), same(before));
      expect(grow(200, 180), same(before));
      expect(grow(150, 160), same(before));
    });
  });

  group('PN-EDT-019 reading order', () {
    test('the writing first, then everything in the order added', () {
      final layout = PageLayout.plain
          .withPicture(picture(), textBottom: 0)
          .withTextBox(textBottom: 0, at: (x: 0, y: 0))
          .withPicture(picture(), textBottom: 0);
      expect(layout.readingOrder, [
        null,
        layout.pictures.first.id,
        layout.boxes.single.id,
        layout.pictures.last.id,
      ]);
    });

    test('moving and stacking change nothing', () {
      final layout = PageLayout.plain
          .withTextBox(textBottom: 0)
          .withTextBox(textBottom: 0);
      final first = layout.boxes.first;
      final changed = layout
          .updateBox(first.place(first.placement.moveBy(0, 900)))
          .bringToFront(first.id);
      expect(changed.readingOrder, layout.readingOrder);
    });

    test('Undo puts a box or picture back in its place', () {
      final layout = PageLayout.plain
          .withTextBox(textBottom: 0)
          .withPicture(picture(), textBottom: 0)
          .withTextBox(textBottom: 0);
      final box = layout.boxes.first;
      final piece = layout.pictures.single;
      final removed = layout.removeBox(box.id).removePiece(piece.id);
      expect(removed.readingOrder, [null, layout.boxes.last.id]);
      expect(
        removed.restorePiece(piece).restoreBox(box).readingOrder,
        layout.readingOrder,
      );
    });

    test('things missing from the order come last', () {
      final box = PageLayout.plain.withTextBox(textBottom: 0).boxes.single;
      final layout = PageLayout(
        writing: const Placement(x: 0, y: 0, width: 100, height: 0),
        boxes: [box],
      );
      expect(layout.readingOrder, [null, box.id]);
    });
  });

  group('PN-EDT-009 rotating', () {
    test('turns clockwise and snaps straight near a quarter turn', () {
      const box = Placement(x: 0, y: 0, width: 100, height: 100);
      expect(box.rotateTo(30).rotation, 30);
      expect(box.rotateTo(-30).rotation, 330);
      expect(box.rotateTo(93).rotation, 90);
      expect(box.rotateTo(358).rotation, 0);
      expect(box.rotateTo(30).moveBy(10, 0).rotation, 30);
    });
  });

  group('PN-DAT-023 taking a picture off the page', () {
    test('can be undone', () {
      final layout = PageLayout.plain.withPicture(picture(), textBottom: 0);
      final piece = layout.pictures.single;
      final without = layout.removePiece(piece.id);
      expect(without.pictures, isEmpty);
      expect(without.isScrapbook, isTrue);
      expect(without.restorePiece(piece), layout);
    });
  });
}
