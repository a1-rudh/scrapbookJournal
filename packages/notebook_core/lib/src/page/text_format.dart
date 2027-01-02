/// What a line of writing is (PN-EDT-002).
///
/// The names are stored, so they must never change.
enum LineKind {
  normal,
  heading1,
  heading2,
  heading3,
  bullet,
  numbered,
  check,
  quote,
}

/// How some letters are shown (PN-EDT-001).
///
/// The names are stored, so they must never change.
enum TextMark { bold, italic, underline, strikethrough }

/// The formatting of one line.
final class LineFormat {
  const LineFormat({
    this.kind = LineKind.normal,
    this.indent = 0,
    this.isDone = false,
  });

  /// An ordinary line.
  static const plain = LineFormat();

  /// The deepest a line can be indented.
  static const maxIndent = 8;

  final LineKind kind;

  /// How many steps the line is indented, such as an item in a list inside a
  /// list.
  final int indent;

  /// Whether the box of a checklist item is ticked.
  final bool isDone;

  @override
  bool operator ==(Object other) =>
      other is LineFormat &&
      other.kind == kind &&
      other.indent == indent &&
      other.isDone == isDone;

  @override
  int get hashCode => Object.hash(kind, indent, isDone);
}

/// Letters with a mark: from [start] up to, but not including, [end].
typedef MarkedRange = ({int start, int end, TextMark mark});

/// The formatting of a piece of writing, kept beside its plain text
/// (ADR-0011): the lines that are headings, list items or quotes, and the
/// letters that are bold and so on.
///
/// The text itself has no symbols for it, so a search, a word count or a card
/// reads just the words. No editor's own format is used (PN-EDT-017).
final class TextFormat {
  const TextFormat._(this.lines, this.marks);

  /// Lines are counted from 0. Ordinary lines are left out, and marks that
  /// touch become one, so that the same formatting is always equal.
  factory TextFormat({
    Map<int, LineFormat> lines = const {},
    Iterable<MarkedRange> marks = const [],
  }) {
    final sorted = [
      for (final range in marks)
        if (range.start >= 0 && range.end > range.start) range,
    ]..sort(_compare);
    final joined = <MarkedRange>[];
    for (final range in sorted) {
      final last = joined.lastOrNull;
      if (last != null && last.mark == range.mark && last.end >= range.start) {
        joined.last = (
          start: last.start,
          end: range.end > last.end ? range.end : last.end,
          mark: last.mark,
        );
      } else {
        joined.add(range);
      }
    }
    final numbers = [
      for (final MapEntry(:key, :value) in lines.entries)
        if (key >= 0 && value != LineFormat.plain) key,
    ]..sort();
    if (numbers.isEmpty && joined.isEmpty) return none;
    return TextFormat._(
      Map.unmodifiable({for (final number in numbers) number: lines[number]!}),
      List.unmodifiable(joined),
    );
  }

  /// Plain writing.
  static const none = TextFormat._({}, []);

  /// The lines that aren't ordinary, by their number.
  final Map<int, LineFormat> lines;

  /// The marked letters: first everything bold, then italic and so on.
  final List<MarkedRange> marks;

  bool get isEmpty => lines.isEmpty && marks.isEmpty;

  /// The format of the line with [number].
  LineFormat line(int number) => lines[number] ?? LineFormat.plain;

  /// This formatting without anything that lies outside [text], in case the
  /// two don't belong together.
  TextFormat fitting(String text) {
    if (isEmpty) return this;
    final count = '\n'.allMatches(text).length + 1;
    if (lines.keys.every((number) => number < count) &&
        marks.every((range) => range.end <= text.length)) {
      return this;
    }
    return TextFormat(
      lines: {
        for (final MapEntry(:key, :value) in lines.entries)
          if (key < count) key: value,
      },
      marks: [
        for (final (:start, :end, :mark) in marks)
          (
            start: start,
            end: end > text.length ? text.length : end,
            mark: mark,
          ),
      ],
    );
  }

  static int _compare(MarkedRange a, MarkedRange b) => a.mark != b.mark
      ? a.mark.index.compareTo(b.mark.index)
      : a.start.compareTo(b.start);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TextFormat ||
        other.lines.length != lines.length ||
        other.marks.length != marks.length) {
      return false;
    }
    for (final MapEntry(:key, :value) in lines.entries) {
      if (other.lines[key] != value) return false;
    }
    for (var i = 0; i < marks.length; i++) {
      if (other.marks[i] != marks[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll([
      for (final MapEntry(:key, :value) in lines.entries) (key, value),
    ]),
    Object.hashAll(marks),
  );
}
