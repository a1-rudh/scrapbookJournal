import 'package:flutter/widgets.dart';
import 'package:notebook_core/notebook_core.dart';

/// Writing that colours itself as code when it has a [language]
/// (PN-EDT-024). Code panels are always dark, so the colours are too.
class CodeTextController extends TextEditingController {
  CodeTextController({super.text});

  /// The language of the code, or null to show plain text. The box sets it
  /// as it is built.
  CodeLanguage? language;

  static const _styles = {
    CodeKind.keyword: TextStyle(color: Color(0xFF569CD6)),
    CodeKind.type: TextStyle(color: Color(0xFF4EC9B0)),
    CodeKind.literal: TextStyle(color: Color(0xFF569CD6)),
    CodeKind.number: TextStyle(color: Color(0xFFB5CEA8)),
    CodeKind.string: TextStyle(color: Color(0xFFCE9178)),
    CodeKind.comment: TextStyle(
      color: Color(0xFF6A9955),
      fontStyle: FontStyle.italic,
    ),
    CodeKind.variable: TextStyle(color: Color(0xFF9CDCFE)),
    CodeKind.directive: TextStyle(color: Color(0xFFC586C0)),
    CodeKind.tag: TextStyle(color: Color(0xFF569CD6)),
    CodeKind.attribute: TextStyle(color: Color(0xFF9CDCFE)),
    CodeKind.heading: TextStyle(
      color: Color(0xFF569CD6),
      fontWeight: FontWeight.bold,
    ),
    CodeKind.emphasis: TextStyle(color: Color(0xFFDCDCAA)),
  };

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final language = this.language;
    // While a word is being composed (on a phone keyboard, or in Chinese or
    // Japanese) it is underlined as usual.
    if (language == null || (withComposing && value.isComposingRangeValid)) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final children = <TextSpan>[];
    var at = 0;
    for (final span in highlightCode(text, language)) {
      if (span.start > at) {
        children.add(TextSpan(text: text.substring(at, span.start)));
      }
      children.add(
        TextSpan(
          text: text.substring(span.start, span.end),
          style: _styles[span.kind],
        ),
      );
      at = span.end;
    }
    if (at < text.length) children.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: style, children: children);
  }
}
