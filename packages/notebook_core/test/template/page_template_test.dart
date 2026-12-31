import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

void main() {
  group('PN-UI-009 the templates that come with the app', () {
    test('have different ids and names, and say what they are for', () {
      expect({for (final t in builtInTemplates) t.id}, hasLength(15));
      expect({for (final t in builtInTemplates) t.name}, hasLength(15));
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
          for (final drawing in page.drawings) drawing.placement,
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
        expect(template.writing.text, isEmpty, reason: 'it would be lost');
        final ids = page.readingOrder.whereType<EntityId>();
        expect(
          ids,
          hasLength(
            page.boxes.length + page.pictures.length + page.drawings.length,
          ),
        );
      });
    }

    test('PN-JRN-012 only those about wellbeing ask for a mood', () {
      for (final template in builtInTemplates) {
        expect(
          template.moodSpot,
          template.group == TemplateGroup.wellbeing
              ? MoodSpot.page
              : MoodSpot.none,
          reason: template.name,
        );
      }
    });

    test('a guitar tab starts with six empty lines, all as long', () {
      final page = builtInTemplates
          .firstWhere((t) => t.id == 'guitar_tabs')
          .newPage();
      final tabs = page.boxes.where((b) => b.style.look == BoxLook.code);
      expect(tabs, hasLength(3));
      for (final tab in tabs) {
        final lines = tab.text.split('\n');
        expect([for (final line in lines) line[0]], 'eBGDAE'.split(''));
        // A phone 346 wide has room for 31 letters of its code font.
        expect({for (final line in lines) line.length}, {28});
      }
    });

    test('parts share a row as asked, and boxes start empty', () {
      const template = PageTemplate(
        id: 'x',
        name: 'x',
        about: 'x',
        group: TemplateGroup.learning,
        writing: WritingPart('a', 'a'),
        rows: [
          [WritingPart('b', 'b', share: 2), DrawingPart()],
        ],
      );
      final page = template.newPage();
      final wide = page.boxes.single.placement;
      final narrow = page.drawings.single.placement;
      expect(wide.width, closeTo(narrow.width * 2, 0.001));
      expect(narrow.x + narrow.width, closeTo(760, 0.001));
      expect(page.boxes.single.text, isEmpty);
    });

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
