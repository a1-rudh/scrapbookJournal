import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notebook/src/writing/parchment_writing.dart';
import 'package:notebook/src/writing/writing_controller.dart';
import 'package:notebook_core/notebook_core.dart';

MarkedRange marked(int start, int end, [TextMark mark = TextMark.bold]) =>
    (start: start, end: end, mark: mark);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  WritingController writing([
    String text = '',
    TextFormat format = TextFormat.none,
  ]) {
    final controller = WritingController(text: text, format: format);
    addTearDown(controller.dispose);
    return controller;
  }

  /// Types [letters] at the cursor, one at a time, as a keyboard does.
  void type(WritingController writing, String letters) {
    for (final letter in letters.split('')) {
      final at = writing.rich.selection.start;
      writing.rich.replaceText(
        at,
        writing.rich.selection.end - at,
        letter,
        selection: TextSelection.collapsed(offset: at + 1),
      );
    }
  }

  void backspace(WritingController writing) {
    final at = writing.rich.selection.baseOffset;
    writing.rich.replaceText(
      at - 1,
      1,
      '',
      selection: TextSelection.collapsed(offset: at - 1),
    );
  }

  void select(WritingController writing, int start, [int? end]) =>
      writing.rich.updateSelection(
        TextSelection(baseOffset: start, extentOffset: end ?? start),
      );

  group('PN-EDT-017 the editor and our own format', () {
    test('turn into each other without losing anything', () {
      final random = Random(7);
      const words = ['arm', 'motor', 'Zürich', '😀', 'a', '  ', '- x', '#1'];
      for (var round = 0; round < 300; round++) {
        final lines = [
          for (var i = random.nextInt(7); i >= 0; i--)
            [
              for (var w = random.nextInt(5); w > 0; w--)
                words[random.nextInt(words.length)],
            ].join(' '),
        ];
        final text = lines.join('\n');
        final marks = <MarkedRange>[];
        var start = 0;
        for (final line in lines) {
          // A mark never covers the end of a line.
          for (var i = random.nextInt(3); i > 0 && line.isNotEmpty; i--) {
            final from = random.nextInt(line.length);
            marks.add(
              marked(
                start + from,
                start + from + 1 + random.nextInt(line.length - from),
                TextMark.values[random.nextInt(TextMark.values.length)],
              ),
            );
          }
          start += line.length + 1;
        }
        final format = TextFormat(
          lines: {
            for (var i = 0; i < lines.length; i++)
              if (random.nextBool())
                i: () {
                  final kind =
                      LineKind.values[random.nextInt(LineKind.values.length)];
                  return LineFormat(
                    kind: kind,
                    indent: random.nextInt(4),
                    isDone: kind == LineKind.check && random.nextBool(),
                  );
                }(),
          },
          marks: marks,
        );
        expect(fromParchment(toParchment(text, format)), (
          text,
          format,
        ), reason: 'round $round: $format');
      }
    });

    test('a mark over several lines covers the letters of each', () {
      final (text, format) = fromParchment(
        toParchment('One\ntwo', TextFormat(marks: [marked(1, 6)])),
      );
      expect(text, 'One\ntwo');
      expect(format.marks, [marked(1, 3), marked(4, 6)]);
    });
  });

  group('PN-EDT-001 PN-EDT-002 the buttons', () {
    test('mark the chosen letters, and take the mark off again', () {
      final box = writing('Red wire');
      select(box, 0, 3);
      box.toggleMark(TextMark.bold);
      expect(box.format.marks, [marked(0, 3)]);
      expect(box.marks, {TextMark.bold});
      box.toggleMark(TextMark.bold);
      expect(box.format, TextFormat.none);
    });

    test('turned on with nothing chosen, change what is typed next', () {
      final box = writing();
      type(box, 'a');
      box.toggleMark(TextMark.italic);
      type(box, 'bc');
      box.toggleMark(TextMark.italic);
      type(box, 'd');
      expect(box.text, 'abcd');
      expect(box.format.marks, [marked(1, 3, TextMark.italic)]);
    });

    test('a line is one kind at a time', () {
      final box = writing('Parts');
      for (final kind in LineKind.values.skip(1)) {
        box.toggleKind(kind);
        expect(box.format.lines, {0: LineFormat(kind: kind)});
      }
      box.toggleKind(LineKind.quote);
      expect(box.format, TextFormat.none);
    });

    test('change every chosen line', () {
      final box = writing('One\ntwo\nthree');
      select(box, 1, 6);
      box.toggleKind(LineKind.numbered);
      expect(box.format.lines, {
        0: const LineFormat(kind: LineKind.numbered),
        1: const LineFormat(kind: LineKind.numbered),
      });
    });

    test('a ticked item that becomes a heading loses its tick', () {
      final box = writing(
        'Done',
        TextFormat(
          lines: {0: const LineFormat(kind: LineKind.check, isDone: true)},
        ),
      );
      box.toggleKind(LineKind.heading2);
      expect(box.format.lines, {0: const LineFormat(kind: LineKind.heading2)});
      box.toggleKind(LineKind.check);
      expect(box.format.lines, {0: const LineFormat(kind: LineKind.check)});
    });

    test('move an item right and left, but not too far', () {
      final box = writing('Item')..toggleKind(LineKind.bullet);
      for (var i = 0; i < 12; i++) {
        box.indent(1);
      }
      expect(box.line.indent, LineFormat.maxIndent);
      for (var i = 0; i < 12; i++) {
        box.indent(-1);
      }
      expect(box.format.lines, {0: const LineFormat(kind: LineKind.bullet)});
    });
  });

  group('PN-EDT-002 typing', () {
    for (final (letters, kind) in [
      ('# ', LineKind.heading1),
      ('## ', LineKind.heading2),
      ('### ', LineKind.heading3),
      ('- ', LineKind.bullet),
      ('* ', LineKind.bullet),
      ('1. ', LineKind.numbered),
      ('[] ', LineKind.check),
      ('[ ] ', LineKind.check),
      ('> ', LineKind.quote),
    ]) {
      test('"$letters" at the start of a line makes it ${kind.name}', () {
        final box = writing('First\n\nLast');
        select(box, 6);
        type(box, '${letters}Hi');
        expect(box.text, 'First\nHi\nLast');
        expect(box.format.lines, {1: LineFormat(kind: kind)});
      });
    }

    test('the same letters later in a line stay letters', () {
      final box = writing();
      type(box, 'a - b # c');
      expect(box.text, 'a - b # c');
      expect(box.format, TextFormat.none);
    });

    test('backspace straight after a shortcut brings the letters back', () {
      final box = writing('First\n');
      select(box, 6);
      type(box, '- ');
      expect(box.text, 'First\n');
      backspace(box);
      expect(box.text, 'First\n- ');
      expect(box.format, TextFormat.none);
    });

    test('Enter goes on with a list, and ends it on an empty item', () {
      final box = writing();
      type(box, '- One\nTwo\n');
      expect(box.format.lines.keys, [0, 1, 2]);
      type(box, '\n');
      expect(box.text, 'One\nTwo\n');
      expect(box.format.lines.keys, [0, 1]);
    });

    test('Enter after a heading starts an ordinary line', () {
      final box = writing();
      type(box, '# Parts\nMotors');
      expect(box.format.lines, {0: const LineFormat(kind: LineKind.heading1)});
    });

    test('Enter after a ticked item makes one that is not ticked', () {
      final box = writing(
        'Belt',
        TextFormat(
          lines: {0: const LineFormat(kind: LineKind.check, isDone: true)},
        ),
      );
      select(box, 4);
      type(box, '\nPlate');
      expect(box.format.lines[1], const LineFormat(kind: LineKind.check));
      expect(box.format.lines[0]?.isDone, isTrue);
    });

    test('backspace at the start of an item makes it ordinary', () {
      final box = writing(
        'One\nTwo',
        TextFormat(
          lines: {
            1: const LineFormat(kind: LineKind.check, isDone: true, indent: 1),
          },
        ),
      );
      select(box, 4);
      backspace(box);
      expect(box.line.indent, 0);
      expect(box.line.kind, LineKind.check);
      backspace(box);
      expect(box.format, TextFormat.none);
      expect(box.text, 'One\nTwo');
      backspace(box);
      expect(box.text, 'OneTwo');
    });

    test('undo and redo bring formatting back', () async {
      final box = writing('Parts');
      box.toggleKind(LineKind.heading1);
      await Future<void>.delayed(const Duration(milliseconds: 600));
      expect(box.canUndo, isTrue);
      box.undo();
      expect(box.format, TextFormat.none);
      box.redo();
      expect(box.format.lines, {0: const LineFormat(kind: LineKind.heading1)});
    });
  });

  group('PN-EDT-020 a box that becomes code', () {
    final format = TextFormat(marks: [marked(0, 3)]);

    test('keeps its formatting while nothing is typed', () {
      final box = writing('Red wire', format);
      expect(box.rich.document.length, 9);
      expect(box.code.text, 'Red wire');
      expect(box.format, format);
      expect(box.rich.document.length, 9);
      expect(box.format, format);
    });

    test('is plain once something is typed', () {
      final box = writing('Red wire', format);
      box.code.text = 'red()';
      expect((box.text, box.format), ('red()', TextFormat.none));
    });

    test('keeps what was typed when it becomes paper', () {
      final box = writing('a');
      select(box, 1);
      type(box, 'b');
      expect(box.code.text, 'ab');
      box.code.text = 'abc';
      expect(box.rich.document.toPlainText(), 'abc\n');
    });
  });

  test('moving the cursor is not a change', () {
    final box = writing('Red wire', TextFormat(marks: [marked(0, 3)]));
    final before = (box.text, box.format);
    select(box, 2, 5);
    expect((box.text, box.format), before);
  });
}
