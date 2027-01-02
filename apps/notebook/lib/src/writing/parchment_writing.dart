import 'dart:math';

import 'package:fleather/fleather.dart';
import 'package:notebook_core/notebook_core.dart';

/// Turns writing into the editor's own document and back. Nothing else knows
/// how the editor keeps its formatting (ADR-0005, PN-EDT-017).

const markAttributes = <TextMark, ParchmentAttribute<dynamic>>{
  TextMark.bold: ParchmentAttribute.bold,
  TextMark.italic: ParchmentAttribute.italic,
  TextMark.underline: ParchmentAttribute.underline,
  TextMark.strikethrough: ParchmentAttribute.strikethrough,
};

/// Every kind of line but an ordinary one.
final kindAttributes = <LineKind, ParchmentAttribute<dynamic>>{
  LineKind.heading1: ParchmentAttribute.h1,
  LineKind.heading2: ParchmentAttribute.h2,
  LineKind.heading3: ParchmentAttribute.h3,
  LineKind.bullet: ParchmentAttribute.ul,
  LineKind.numbered: ParchmentAttribute.ol,
  LineKind.check: ParchmentAttribute.cl,
  LineKind.quote: ParchmentAttribute.bq,
};

/// The editor's document for [text] with [format].
ParchmentDocument toParchment(String text, TextFormat format) {
  final fitting = format.fitting(text);
  final delta = Delta();
  var start = 0;
  for (final (number, line) in text.split('\n').indexed) {
    final end = start + line.length;
    final ranges = [
      for (final range in fitting.marks)
        if (range.start < end && range.end > start) range,
    ];
    // Cut the line wherever a mark starts or ends.
    final cuts = {
      start,
      end,
      for (final range in ranges) ...[
        max(start, range.start),
        min(end, range.end),
      ],
    }.toList()..sort();
    for (var i = 0; i + 1 < cuts.length; i++) {
      final (from, to) = (cuts[i], cuts[i + 1]);
      final attributes = <String, dynamic>{
        for (final range in ranges)
          if (range.start <= from && range.end >= to)
            ...markAttributes[range.mark]!.toJson(),
      };
      delta.insert(
        text.substring(from, to),
        attributes.isEmpty ? null : attributes,
      );
    }
    final attributes = _lineAttributes(fitting.line(number));
    delta.insert('\n', attributes.isEmpty ? null : attributes);
    start = end + 1;
  }
  return ParchmentDocument.fromDelta(delta);
}

Map<String, dynamic> _lineAttributes(LineFormat line) => {
  ...?kindAttributes[line.kind]?.toJson(),
  if (line.kind == LineKind.check && line.isDone)
    ...ParchmentAttribute.checked.toJson(),
  if (line.indent > 0)
    ...ParchmentAttribute.indent.withLevel(line.indent).toJson(),
};

/// The plain text and formatting of [document].
(String, TextFormat) fromParchment(ParchmentDocument document) {
  final text = StringBuffer();
  final lines = <int, LineFormat>{};
  final marks = <MarkedRange>[];
  var number = 0;
  for (final operation in document.toDelta().toList()) {
    final data = operation.data;
    final style = ParchmentStyle.fromJson(operation.attributes);
    final start = text.length;
    // Something other than text can't get in, but would count as one letter.
    final inserted = data is String ? data : '\uFFFC';
    text.write(inserted);
    if (style.isEmpty) {
      number += '\n'.allMatches(inserted).length;
      continue;
    }
    for (final MapEntry(key: mark, value: attribute)
        in markAttributes.entries) {
      if (style.containsSame(attribute)) {
        marks.add((start: start, end: text.length, mark: mark));
      }
    }
    final line = lineFormatOf(style);
    for (final _ in '\n'.allMatches(inserted)) {
      lines[number++] = line;
    }
  }
  // The editor always has one empty line at the end.
  final all = text.toString();
  return (
    all.endsWith('\n') ? all.substring(0, all.length - 1) : all,
    TextFormat(lines: lines, marks: marks),
  );
}

/// The format of a line with [style].
LineFormat lineFormatOf(ParchmentStyle style) {
  final kind =
      kindAttributes.entries
          .where((entry) => style.containsSame(entry.value))
          // In a list, that matters more than being a heading.
          .lastOrNull
          ?.key ??
      LineKind.normal;
  return LineFormat(
    kind: kind,
    indent: min(
      style.value(ParchmentAttribute.indent) ?? 0,
      LineFormat.maxIndent,
    ),
    isDone:
        kind == LineKind.check &&
        style.containsSame(ParchmentAttribute.checked),
  );
}
