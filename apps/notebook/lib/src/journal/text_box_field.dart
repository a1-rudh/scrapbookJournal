import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../theme/app_theme.dart';
import '../theme/paper_sheet.dart';

/// A box of writing with its look and name (owner's choice of 2026-12-27):
/// lined paper, plain text, code or a sticky note.
class TextBoxField extends StatelessWidget {
  const TextBoxField({
    required this.controller,
    this.style = const BoxStyle(),
    this.minLines = 1,
    this.autofocus = false,
    super.key,
  });

  final TextEditingController controller;
  final BoxStyle style;
  final int minLines;
  final bool autofocus;

  /// The writing's size, and the distance between the lines it sits on.
  static const fontSize = 16.0;
  static const lineHeight = 28.0;

  static const _codeBackground = Color(0xFF1E1E1E);
  static const _codeText = Color(0xFFD4D4D4);
  static const _codeLabel = Color(0xFF9CDCFE);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = (theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
      fontSize: fontSize,
      height: lineHeight / fontSize,
    );
    final isCode = style.look == BoxLook.code;
    final textStyle = isCode
        ? base.copyWith(
            fontFamily: 'Consolas',
            fontFamilyFallback: const [
              'Cascadia Mono',
              'Roboto Mono',
              'Droid Sans Mono',
              'monospace',
            ],
            fontSize: 14,
            height: 22 / 14,
            color: _codeText,
          )
        : base;
    final isLined = style.look == BoxLook.lined;
    // Keeps the writing on the lines when the device uses larger text.
    final lineSpacing =
        MediaQuery.textScalerOf(context).scale(fontSize) * base.height!;

    Widget field = TextField(
      controller: controller,
      autofocus: autofocus,
      minLines: minLines,
      maxLines: null,
      style: textStyle,
      strutStyle: isLined
          ? StrutStyle.fromTextStyle(textStyle, forceStrutHeight: true)
          : null,
      textCapitalization: isCode
          ? TextCapitalization.none
          : TextCapitalization.sentences,
      autocorrect: !isCode,
      enableSuggestions: !isCode,
      cursorColor: isCode ? _codeText : null,
      decoration: InputDecoration.collapsed(
        hintText: isCode ? 'Code here...' : 'Write here...',
        hintStyle: isCode
            ? textStyle.copyWith(color: _codeText.withValues(alpha: 0.4))
            : null,
      ),
    );

    if (style.label.isNotEmpty) {
      final label = Text(
        style.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelLarge?.copyWith(
          color: switch (style.look) {
            BoxLook.code => _codeLabel,
            BoxLook.sticky => theme.colorScheme.onSurface,
            _ => theme.colorScheme.primary,
          },
          fontWeight: FontWeight.w600,
        ),
      );
      field = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // On lined paper the name takes one line, so the writing stays on
          // the lines below it.
          if (isLined)
            SizedBox(
              height: lineSpacing,
              child: Align(alignment: Alignment.centerLeft, child: label),
            )
          else ...[
            label,
            const SizedBox(height: 8),
          ],
          field,
        ],
      );
    }

    return switch (style.look) {
      BoxLook.lined => PaperSheet(lineSpacing: lineSpacing, child: field),
      BoxLook.plain => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: field,
      ),
      BoxLook.code => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _codeBackground,
          borderRadius: BorderRadius.circular(6),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: field,
      ),
      BoxLook.sticky => Material(
        color: postItColor(theme.brightness),
        elevation: 3,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(2),
        child: Padding(padding: const EdgeInsets.all(20), child: field),
      ),
    };
  }
}

/// The looks, with their names and icons, for menus.
const boxLooks = [
  (BoxLook.lined, 'Lined paper', Icons.notes),
  (BoxLook.plain, 'Plain', Icons.text_fields),
  (BoxLook.code, 'Code', Icons.code),
  (BoxLook.sticky, 'Sticky note', Icons.sticky_note_2_outlined),
];
