import 'package:fleather/fleather.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import 'writing_controller.dart';
import 'writing_style.dart';

/// Where formatted writing is written: headings, lists, checklists and quotes
/// (PN-EDT-001, PN-EDT-002). It grows with its text.
class RichField extends StatelessWidget {
  const RichField({
    required this.controller,
    required this.style,
    required this.hint,
    this.minLines = 1,
    this.autofocus = false,
    this.isReadOnly = false,
    super.key,
  });

  final WritingController controller;

  /// How ordinary writing looks. It needs a size and a height.
  final TextStyle style;

  /// Shown while there is no writing.
  final String hint;
  final int minLines;
  final bool autofocus;
  final bool isReadOnly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: line * minLines),
      child: Stack(
        children: [
          // The empty lines below the writing.
          Positioned.fill(
            child: MouseRegion(
              cursor: SystemMouseCursors.text,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: isReadOnly ? null : controller.writeAtEnd,
              ),
            ),
          ),
          IgnorePointer(
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) => controller.isEmpty
                  ? Text(
                      hint,
                      style: style.copyWith(color: theme.hintColor),
                      strutStyle: StrutStyle.fromTextStyle(
                        style,
                        forceStrutHeight: true,
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          SizedBox(
            key: controller.contentKey,
            width: double.infinity,
            child: FleatherTheme(
              data: _theme(context),
              child: FleatherEditor(
                controller: controller.rich,
                focusNode: controller.focusNode,
                autofocus: autofocus,
                readOnly: isReadOnly,
                // The page scrolls instead.
                scrollable: false,
                clipboardManager: const _OwnClipboard(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  FleatherThemeData _theme(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    TextBlockTheme block(LineKind kind, {BoxDecoration? decoration}) =>
        TextBlockTheme(
          style: lineStyle(kind, style),
          // Space between lines would take the writing off the ruled lines.
          spacing: const VerticalSpacing.zero(),
          decoration: decoration,
        );
    return FleatherThemeData.fallback(context).copyWith(
      bold: markStyles[TextMark.bold],
      italic: markStyles[TextMark.italic],
      underline: markStyles[TextMark.underline],
      strikethrough: markStyles[TextMark.strikethrough],
      paragraph: block(LineKind.normal),
      lists: block(LineKind.bullet),
      heading1: block(LineKind.heading1),
      heading2: block(LineKind.heading2),
      heading3: block(LineKind.heading3),
      quote: block(
        LineKind.quote,
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(width: 3, color: colors.outline),
          ),
        ),
      ),
    );
  }
}

/// Copies plain text, as any app can read it, and remembers its formatting so
/// that pasting in MindScribe brings that too. Nothing but the text leaves the
/// app, and the formatting is gone when it closes.
class _OwnClipboard extends ClipboardManager {
  const _OwnClipboard();

  static FleatherClipboardData? _copied;

  @override
  Future<void> setData(FleatherClipboardData data) async {
    _copied = data;
    await Clipboard.setData(ClipboardData(text: data.plainText ?? ''));
  }

  @override
  Future<FleatherClipboardData?> getData() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (text == null) return null;
    // Windows ends its lines with two letters.
    final plain = text.replaceAll('\r\n', '\n');
    return plain == _copied?.plainText?.replaceAll('\r\n', '\n')
        ? _copied
        : FleatherClipboardData(plainText: plain);
  }
}
