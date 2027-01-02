import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

MarkedRange bold(int start, int end) =>
    (start: start, end: end, mark: TextMark.bold);
MarkedRange italic(int start, int end) =>
    (start: start, end: end, mark: TextMark.italic);

void main() {
  group('PN-EDT-001 PN-EDT-002 formatting', () {
    test('is equal however it was made', () {
      final a = TextFormat(
        lines: {
          2: const LineFormat(kind: LineKind.bullet),
          0: const LineFormat(kind: LineKind.heading1),
          1: LineFormat.plain,
        },
        marks: [bold(4, 8), italic(0, 2), bold(0, 4)],
      );
      final b = TextFormat(
        lines: {
          0: const LineFormat(kind: LineKind.heading1),
          2: const LineFormat(kind: LineKind.bullet),
        },
        marks: [bold(0, 8), italic(0, 2)],
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.line(1), LineFormat.plain);
    });

    test('marks that overlap become one, others stay apart', () {
      expect(TextFormat(marks: [bold(0, 9), bold(2, 4), bold(10, 12)]).marks, [
        bold(0, 9),
        bold(10, 12),
      ]);
    });

    test('nothing formatted is none', () {
      expect(
        TextFormat(lines: {3: LineFormat.plain}, marks: [bold(5, 5)]),
        same(TextFormat.none),
      );
    });

    test('differs by kind, indent, tick and mark', () {
      TextFormat line(LineFormat format) => TextFormat(lines: {0: format});
      const item = LineFormat(kind: LineKind.check);
      for (final other in [
        const LineFormat(kind: LineKind.bullet),
        const LineFormat(kind: LineKind.check, indent: 1),
        const LineFormat(kind: LineKind.check, isDone: true),
      ]) {
        expect(line(item), isNot(line(other)));
      }
      expect(
        TextFormat(marks: [bold(0, 1)]),
        isNot(TextFormat(marks: [italic(0, 1)])),
      );
    });

    test('leaves out what lies outside the text', () {
      final format = TextFormat(
        lines: {
          0: const LineFormat(kind: LineKind.heading1),
          2: const LineFormat(kind: LineKind.bullet),
        },
        marks: [bold(1, 9), bold(20, 22)],
      );
      expect(
        format.fitting('One\ntwo'),
        TextFormat(
          lines: {0: const LineFormat(kind: LineKind.heading1)},
          marks: [bold(1, 7)],
        ),
      );
      const long = 'One\ntwo\nthree, and a few more';
      expect(format.fitting(long), same(format));
    });
  });

  group('PN-EDT-001 a formatted page', () {
    final format = TextFormat(marks: [bold(0, 3)]);

    test('stays plain when only its formatting changes', () {
      final page = PageLayout.plain.formatWriting(format);
      expect(page.isScrapbook, isFalse);
      expect(page, isNot(PageLayout.plain));
      expect(page.formatWriting(TextFormat.none), PageLayout.plain);
    });

    test('keeps its formatting when boxes are added, moved or copied', () {
      var page = PageLayout.plain
          .formatWriting(format)
          .withTextBox(textBottom: 100);
      final box = page.boxes.single.withText('Red wire', format);
      page = page
          .updateBox(box.place(box.placement.moveBy(0, 20)))
          .styleWriting(const BoxStyle(look: BoxLook.plain))
          .copy();
      expect(page.writingFormat, format);
      expect(page.boxes.single.format, format);
      expect(page.boxes.single.id, isNot(box.id));
    });

    test('has none left once it is emptied', () {
      var page = PageLayout.plain
          .formatWriting(format)
          .withTextBox(textBottom: 100);
      page = page.updateBox(page.boxes.single.withText('Red', format));
      expect(page.emptied().writingFormat, TextFormat.none);
      expect(page.emptied().boxes.single.format, TextFormat.none);
    });
  });
}
