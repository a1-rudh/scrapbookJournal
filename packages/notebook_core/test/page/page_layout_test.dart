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
      final layout = PageLayout.plain.withPicture(
        picture(),
        writingHeight: 300,
      );
      expect(layout.isScrapbook, isTrue);
      final writing = layout.writing!;
      final piece = layout.pictures.single.placement;
      expect(piece.y, greaterThan(writing.y + 300));
      expect(piece.width, PageLayout.newPictureWidth);
      // The picture keeps its shape.
      expect(piece.width / piece.height, closeTo(1.5, 1e-9));
      expect(piece.z, greaterThan(writing.z));
    });

    test('a small picture keeps its own size', () {
      final layout = PageLayout.plain.withPicture(
        picture(width: 100, height: 50),
        writingHeight: 0,
      );
      expect(layout.pictures.single.placement.width, 100);
    });

    test('the next picture goes below the last', () {
      final first = PageLayout.plain.withPicture(picture(), writingHeight: 100);
      final second = first.withPicture(picture(), writingHeight: 100);
      expect(
        second.pictures.last.placement.y,
        greaterThan(first.pictures.single.placement.bottom),
      );
    });

    test('the same picture twice is two pieces (PN-DAT-022)', () {
      final shared = picture();
      final layout = PageLayout.plain
          .withPicture(shared, writingHeight: 0)
          .withPicture(shared, writingHeight: 0);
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
          .withPicture(picture(), writingHeight: 0)
          .withPicture(picture(), writingHeight: 0);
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

  group('PN-DAT-023 taking a picture off the page', () {
    test('can be undone', () {
      final layout = PageLayout.plain.withPicture(picture(), writingHeight: 0);
      final piece = layout.pictures.single;
      final without = layout.removePiece(piece.id);
      expect(without.pictures, isEmpty);
      expect(without.isScrapbook, isTrue);
      expect(without.restorePiece(piece), layout);
    });
  });
}
