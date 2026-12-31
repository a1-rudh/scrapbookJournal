import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  group('PN-UI-009 the templates that come with the app', () {
    test('have different ids and names, and say what they are for', () {
      expect({for (final t in builtInTemplates) t.id}, hasLength(4));
      expect({for (final t in builtInTemplates) t.name}, hasLength(4));
      for (final template in builtInTemplates) {
        expect(template.about, isNotEmpty);
      }
    });

    for (final template in builtInTemplates) {
      test('${template.name} makes a page that fits', () {
        final page = template.newPage();
        expect(page.isScrapbook, isTrue);
        final places = [
          page.writing!,
          for (final box in page.boxes) box.placement,
          for (final piece in page.pictures) piece.placement,
        ];
        for (final (index, a) in places.indexed) {
          expect(a.x, greaterThanOrEqualTo(0));
          expect(a.x + a.width, lessThanOrEqualTo(Placement.pageWidth));
          for (final b in places.skip(index + 1)) {
            final apart =
                a.x + a.width <= b.x ||
                b.x + b.width <= a.x ||
                a.bottom <= b.y ||
                b.bottom <= a.y;
            expect(apart, isTrue, reason: '$index covers another box');
          }
        }
        for (final style in [
          page.writingStyle,
          for (final box in page.boxes) box.style,
        ]) {
          expect(style.label, isNotEmpty);
          expect(style.prompt, isNotEmpty);
        }
        for (final box in page.boxes) {
          expect(box.text, isEmpty, reason: 'a prompt is not writing');
        }
      });
    }

    test('PN-DAT-027 every new page has ids of its own', () {
      Set<EntityId?> ids(PageLayout page) =>
          page.readingOrder.toSet()..remove(null);
      final first = ids(builtInTemplates.first.newPage());
      final second = ids(builtInTemplates.first.newPage());
      expect(first, isNotEmpty);
      expect(first.intersection(second), isEmpty);
    });
  });

  group('a spot for a picture', () {
    final spot = PicturePiece.spot(
      id: EntityId.generate(),
      placement: const Placement(x: 100, y: 50, width: 340, height: 220),
    );
    Picture picture(int width, int height) => Picture(
      id: EntityId.generate(),
      mediaType: 'image/png',
      width: width,
      height: height,
    );

    test('takes a picture of any shape and keeps it inside', () {
      for (final (width, height) in [(400, 200), (300, 900), (500, 500)]) {
        final filled = spot.fill(picture(width, height));
        expect(filled.isSpot, isFalse);
        expect(filled.id, spot.id);
        final place = filled.placement;
        expect(place.width / place.height, closeTo(width / height, 0.001));
        expect(place.x, greaterThanOrEqualTo(100));
        expect(place.y, greaterThanOrEqualTo(50));
        expect(place.x + place.width, lessThanOrEqualTo(440.001));
        expect(place.bottom, lessThanOrEqualTo(270.001));
      }
    });
  });

  test('an entry keeps where it asks for a mood', () {
    final entry = JournalEntry.create(moodSpot: MoodSpot.page);
    expect(entry.edit(text: 'x').withMood(Mood.good).moodSpot, MoodSpot.page);
    expect(entry.withCover(null).moveTo(null).moodSpot, MoodSpot.page);
    expect(JournalEntry.create().moodSpot, MoodSpot.tools);
  });

  test('a box keeps its prompt when its look changes', () {
    const style = BoxStyle(prompt: 'What happened?');
    final changed = style
        .withLook(BoxLook.sticky)
        .withColour(BoxColour.blue)
        .withLanguage(null)
        .withLabel('Day');
    expect(changed.prompt, 'What happened?');
    expect(style, isNot(const BoxStyle()));
  });
}
