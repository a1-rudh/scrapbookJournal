import 'package:flutter/widgets.dart';
import 'package:notebook_core/notebook_core.dart';

/// How a line of [kind] looks where ordinary writing looks like [base].
///
/// Every line is a whole number of ruled lines tall, so that the writing stays
/// on the paper's lines.
TextStyle lineStyle(LineKind kind, TextStyle base) {
  final line = base.fontSize! * base.height!;
  TextStyle heading(double size, {int lines = 1}) => base.copyWith(
    fontSize: size,
    height: line * lines / size,
    fontWeight: FontWeight.w700,
  );
  return switch (kind) {
    LineKind.heading1 => heading(26, lines: 2),
    LineKind.heading2 => heading(21),
    LineKind.heading3 => heading(17.5),
    LineKind.quote => base.copyWith(
      fontStyle: FontStyle.italic,
      color: base.color?.withValues(alpha: 0.75),
    ),
    _ => base,
  };
}

const markStyles = {
  TextMark.bold: TextStyle(fontWeight: FontWeight.bold),
  TextMark.italic: TextStyle(fontStyle: FontStyle.italic),
  TextMark.underline: TextStyle(decoration: TextDecoration.underline),
  TextMark.strikethrough: TextStyle(decoration: TextDecoration.lineThrough),
};

/// Formatted writing to look at, for the small picture of a page.
TextSpan pictureOfWriting(String text, TextFormat format, TextStyle base) {
  if (format.isEmpty) return TextSpan(text: text, style: base);
  final spans = <TextSpan>[];
  final lines = text.split('\n');
  var start = 0;
  var count = 0;
  for (final (number, line) in lines.indexed) {
    final look = format.line(number);
    count = look.kind == LineKind.numbered ? count + 1 : 0;
    final sign = switch (look.kind) {
      LineKind.bullet => '\u2022  ',
      LineKind.numbered => '$count.  ',
      LineKind.check => look.isDone ? '\u2611  ' : '\u2610  ',
      _ => '',
    };
    final isBold = format.marks.any(
      (range) =>
          range.mark == TextMark.bold &&
          range.start <= start &&
          range.end >= start + line.length,
    );
    spans.add(
      TextSpan(
        text:
            '${'    ' * look.indent}$sign$line'
            '${number < lines.length - 1 ? '\n' : ''}',
        style: lineStyle(
          look.kind,
          base,
        ).merge(isBold && line.isNotEmpty ? markStyles[TextMark.bold] : null),
      ),
    );
    start += line.length + 1;
  }
  return TextSpan(style: base, children: spans);
}
