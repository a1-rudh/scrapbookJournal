import 'package:fleather/fleather.dart';
import 'package:flutter/services.dart' show TextSelection;

/// Turns a line into a heading or an item of a list when it starts with a
/// few letters and a space, such as "- " (owner's choice of 2027-01-02).
/// Backspace straight after it brings the letters back.
class LineShortcuts extends AutoFormat {
  const LineShortcuts();

  static final _shortcuts = <String, ParchmentAttribute<dynamic>>{
    '#': ParchmentAttribute.h1,
    '##': ParchmentAttribute.h2,
    '###': ParchmentAttribute.h3,
    '-': ParchmentAttribute.ul,
    '*': ParchmentAttribute.ul,
    '1.': ParchmentAttribute.ol,
    '[]': ParchmentAttribute.cl,
    '[ ]': ParchmentAttribute.cl,
    '>': ParchmentAttribute.bq,
  };

  @override
  AutoFormatResult? apply(
    ParchmentDocument document,
    int position,
    String data,
  ) {
    if (data != ' ') return null;
    final found = document.lookupLine(position);
    final line = found.node;
    if (line is! LineNode) return null;
    final start = position - found.offset;
    final text = line.toPlainText();
    final shortcut = text.substring(0, found.offset);
    final attribute = _shortcuts[shortcut];
    // Not on a line that is one already.
    if (attribute == null ||
        line.style.contains(ParchmentAttribute.heading) ||
        line.style.contains(ParchmentAttribute.block)) {
      return null;
    }
    final rest = text.length - 1 - shortcut.length - 1;
    final change = Delta()
      ..retain(start)
      ..delete(shortcut.length + 1)
      ..retain(rest)
      ..retain(1, attribute.toJson());
    final undo = change.invert(document.toDelta());
    document.compose(change, ChangeSource.local);
    return AutoFormatResult(
      change: change,
      selection: TextSelection.collapsed(offset: start),
      undo: undo,
      undoSelection: TextSelection.collapsed(offset: position + 1),
      undoPositionCandidate: start - 1,
    );
  }
}
