import 'package:notebook_core/notebook_core.dart';
import 'package:test/test.dart';

/// The coloured pieces of [code], as text and kind.
List<(String, CodeKind)> pieces(String code, CodeLanguage language) => [
  for (final span in highlightCode(code, language))
    (code.substring(span.start, span.end), span.kind),
];

const k = CodeKind.keyword,
    t = CodeKind.type,
    l = CodeKind.literal,
    n = CodeKind.number,
    s = CodeKind.string,
    c = CodeKind.comment,
    v = CodeKind.variable,
    d = CodeKind.directive;

void main() {
  group('PN-EDT-024 colouring code', () {
    test('C: types, keywords, numbers, strings, comments, #include', () {
      expect(
        pieces(
          '#include <stdio.h>\n'
          'int main(void) {\n'
          '  /* hi */ return printf("%d\\n", 0x1F); // done\n'
          '}',
          CodeLanguage.c,
        ),
        [
          ('#include <stdio.h>', d),
          ('int', t),
          ('void', t),
          ('/* hi */', c),
          ('return', k),
          (r'"%d\n"', s),
          ('0x1F', n),
          ('// done', c),
        ],
      );
    });

    test('C++, C# and Java know their own words', () {
      expect(pieces('auto p = nullptr;', CodeLanguage.cpp), [
        ('auto', k),
        ('nullptr', l),
      ]);
      expect(pieces('var s = "a\\"b"; // x', CodeLanguage.csharp), [
        ('var', k),
        (r'"a\"b"', s),
        ('// x', c),
      ]);
      expect(pieces('@Override public void run() {}', CodeLanguage.java), [
        ('@Override', d),
        ('public', k),
        ('void', t),
      ]);
    });

    test('Python: keywords, literals, decorators, triple quotes', () {
      expect(
        pieces(
          '@cache\ndef f(x=1.5):\n    """Doc\n    more"""\n    return None  # no',
          CodeLanguage.python,
        ),
        [
          ('@cache', d),
          ('def', k),
          ('1.5', n),
          ('"""Doc\n    more"""', s),
          ('return', k),
          ('None', l),
          ('# no', c),
        ],
      );
    });

    test("MATLAB: % comments, and ' as transpose or a string", () {
      expect(pieces("x = a' + 'it''s'; % note", CodeLanguage.matlab), [
        ("'it''s'", s),
        ('% note', c),
      ]);
      expect(pieces('%{\nblock\n%}\nend', CodeLanguage.matlab), [
        ('%{\nblock\n%}', c),
        ('end', k),
      ]);
    });

    test('Bash and Shell: variables, and # only at a word start', () {
      for (final language in [CodeLanguage.bash, CodeLanguage.shell]) {
        expect(
          pieces(
            r'if [ $# -gt 0 ]; then echo "${1}" $HOME; fi # end',
            language,
          ),
          [
            ('if', k),
            (r'$#', v),
            ('0', n),
            ('then', k),
            (r'"${1}"', s),
            (r'$HOME', v),
            ('fi', k),
            ('# end', c),
          ],
        );
      }
    });

    test('PowerShell: any case, -operators, [types], \$true, <# #>', () {
      expect(
        pieces(
          r'<# about #> IF ($x -EQ [int]5) { $true } # ok',
          CodeLanguage.powershell,
        ),
        [
          ('<# about #>', c),
          ('IF', k),
          (r'$x', v),
          ('-EQ', k),
          ('[int]', t),
          ('5', n),
          (r'$true', l),
          ('# ok', c),
        ],
      );
    });

    test('Batch: REM and :: comments, labels, %variables%', () {
      expect(
        pieces(
          '@echo off\nREM a note\n:: another\n:start\n'
          'set NAME=%1\nfor %%f in (*.txt) do echo %NAME% !X!',
          CodeLanguage.batch,
        ),
        [
          ('echo', k),
          ('off', k),
          ('REM a note', c),
          (':: another', c),
          (':start', t),
          ('set', k),
          ('%1', v),
          ('for', k),
          ('%%f', v),
          ('in', k),
          ('do', k),
          ('echo', k),
          ('%NAME%', v),
          ('!X!', v),
        ],
      );
    });

    test('Make: targets, \$(variables), directives, comments', () {
      expect(
        pieces(
          'CC = gcc # compiler\nall: main.o\n\t\$(CC) -o \$@ \$(addprefix x, \$(SRC))\nifdef DEBUG',
          CodeLanguage.make,
        ),
        [
          ('# compiler', c),
          ('all', t),
          (r'$(CC)', v),
          (r'$@', v),
          (r'$(addprefix x, $(SRC))', v),
          ('ifdef', k),
        ],
      );
    });

    test('HTML and XML: tags, attributes, values, comments, entities', () {
      for (final language in [CodeLanguage.html, CodeLanguage.xml]) {
        expect(
          pieces(
            '<!-- c --><a href="x.html" hidden>A &amp; B</a><br/>',
            language,
          ),
          [
            ('<!-- c -->', c),
            ('<a', CodeKind.tag),
            ('href', CodeKind.attribute),
            ('"x.html"', s),
            ('hidden', CodeKind.attribute),
            ('>', CodeKind.tag),
            ('&amp;', l),
            ('</a', CodeKind.tag),
            ('>', CodeKind.tag),
            ('<br', CodeKind.tag),
            ('/>', CodeKind.tag),
          ],
        );
      }
    });

    test('Markdown: headings, lists, quotes, code, bold, links', () {
      expect(
        pieces(
          '# Title\n- item with `code` and **bold**\n> quoted\n'
          '```\nx = 1\n```\nsee [site](https://a.b)',
          CodeLanguage.markdown,
        ),
        [
          ('# Title', CodeKind.heading),
          ('-', CodeKind.tag),
          ('`code`', s),
          ('**bold**', CodeKind.emphasis),
          ('> quoted', c),
          ('```', s),
          ('x = 1', s),
          ('```', s),
          ('[site](https://a.b)', CodeKind.attribute),
        ],
      );
    });

    test('an unfinished string or comment runs to the end', () {
      expect(pieces('x = "open', CodeLanguage.python), [('"open', s)]);
      expect(pieces('/* open\nint', CodeLanguage.c), [('/* open\nint', c)]);
    });

    test('words inside other words are not keywords', () {
      expect(pieces('format iffy return_value', CodeLanguage.python), isEmpty);
    });

    test('every language can colour any text without failing', () {
      const odd = 'a\'"\\\n\$\${(%%!<#@[-:\n```\n<a b="\n&;';
      for (final language in CodeLanguage.values) {
        final spans = highlightCode(odd, language);
        var last = 0;
        for (final span in spans) {
          expect(span.start, greaterThanOrEqualTo(last), reason: '$language');
          expect(span.end, greaterThan(span.start), reason: '$language');
          expect(span.end, lessThanOrEqualTo(odd.length), reason: '$language');
          last = span.end;
        }
      }
    });
  });
}
