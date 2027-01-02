import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../theme/app_theme.dart';
import '../theme/paper_sheet.dart';
import '../writing/rich_field.dart';
import '../writing/writing_controller.dart';
import '../writing/writing_style.dart';

/// A box of writing with its look, name and colour (owner's choices of
/// 2026-12-27): lined paper, plain text, code or a sticky note.
///
/// A code box shows plain text, coloured by its language. The other looks can
/// have formatting (PN-EDT-001).
class TextBoxField extends StatelessWidget {
  const TextBoxField({
    required this.controller,
    this.style = const BoxStyle(),
    this.minLines = 1,
    this.autofocus = false,
    this.isReadOnly = false,
    super.key,
  }) : text = '',
       format = TextFormat.none;

  /// How the box looks with [text] in it, without anything to write in. For
  /// small pictures of a page, so only the start of a long text is there.
  const TextBoxField.picture({
    required this.text,
    this.format = TextFormat.none,
    this.style = const BoxStyle(),
    this.minLines = 1,
    super.key,
  }) : controller = null,
       autofocus = false,
       isReadOnly = true;

  /// The most a picture shows of the text. More than fits on it.
  static const _pictureLength = 3000;

  /// Null for a picture, which shows [text] with [format].
  final WritingController? controller;
  final String text;
  final TextFormat format;
  final BoxStyle style;
  final int minLines;
  final bool autofocus;

  /// While the page is still being read.
  final bool isReadOnly;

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
            // So that guitar tabs and other wide lines fit on a phone.
            letterSpacing: 0,
            color: _codeText,
          )
        : base;
    final isLined = style.look == BoxLook.lined;
    final colour = style.colour;
    // Keeps the writing on the lines when the device uses larger text.
    final lineSpacing =
        MediaQuery.textScalerOf(context).scale(fontSize) * base.height!;

    final hint = style.prompt.isNotEmpty
        ? style.prompt
        : (isCode ? 'Code here...' : 'Write here...');
    Widget field = switch (controller) {
      null => _text(textStyle, minLines),
      final writing when isCode => TextField(
        controller: writing.code..language = style.language,
        focusNode: writing.focusNode,
        autofocus: autofocus,
        readOnly: isReadOnly,
        minLines: minLines,
        maxLines: null,
        style: textStyle,
        textCapitalization: TextCapitalization.none,
        autocorrect: false,
        enableSuggestions: false,
        cursorColor: _codeText,
        decoration: InputDecoration.collapsed(
          hintText: hint,
          hintStyle: textStyle.copyWith(
            color: _codeText.withValues(alpha: 0.4),
          ),
        ),
      ),
      final writing => RichField(
        controller: writing,
        style: textStyle,
        hint: hint,
        minLines: minLines,
        autofocus: autofocus,
        isReadOnly: isReadOnly,
      ),
    };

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
      BoxLook.lined => PaperSheet(
        lineSpacing: lineSpacing,
        color: colour == null ? null : boxColour(colour, theme.brightness),
        child: field,
      ),
      BoxLook.plain => Container(
        // With a name or a colour it needs more room, or the handle in its
        // corner covers the first letters.
        padding: colour == null && style.label.isEmpty
            ? const EdgeInsets.all(8)
            : const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: colour == null ? null : boxColour(colour, theme.brightness),
          borderRadius: BorderRadius.circular(6),
        ),
        child: field,
      ),
      BoxLook.code => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colour == null ? _codeBackground : codePanelColour(colour),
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
        color: colour == null
            ? postItColor(theme.brightness)
            : boxColour(colour, theme.brightness),
        elevation: 3,
        shadowColor: Colors.black38,
        borderRadius: BorderRadius.circular(2),
        child: Padding(padding: const EdgeInsets.all(20), child: field),
      ),
    };
  }

  /// The writing of a picture, as tall as [lines] lines at least.
  Widget _text(TextStyle textStyle, int lines) => ConstrainedBox(
    constraints: BoxConstraints(
      minHeight: lines * textStyle.fontSize! * textStyle.height!,
    ),
    child: Text.rich(
      pictureOfWriting(
        text.length > _pictureLength ? text.substring(0, _pictureLength) : text,
        style.look == BoxLook.code ? TextFormat.none : format,
        textStyle,
      ),
      strutStyle: style.look == BoxLook.lined && format.isEmpty
          ? StrutStyle.fromTextStyle(textStyle, forceStrutHeight: true)
          : null,
    ),
  );
}

/// The looks, with their names and icons, for menus.
const boxLooks = [
  (BoxLook.lined, 'Lined paper', Icons.notes),
  (BoxLook.plain, 'Plain', Icons.text_fields),
  (BoxLook.code, 'Code', Icons.code),
  (BoxLook.sticky, 'Sticky note', Icons.sticky_note_2_outlined),
];

/// A box colour as a soft tint, for paper, plain boxes and sticky notes.
Color boxColour(BoxColour colour, Brightness brightness) {
  final (light, dark) = switch (colour) {
    BoxColour.yellow => (0xFFFFF1A8, 0xFF453B14),
    BoxColour.orange => (0xFFFFDDBF, 0xFF4A3019),
    BoxColour.red => (0xFFFFD4D1, 0xFF4A2222),
    BoxColour.pink => (0xFFFAD4E8, 0xFF47243A),
    BoxColour.purple => (0xFFE4DAF8, 0xFF352B4A),
    BoxColour.blue => (0xFFD2E4F8, 0xFF1F3650),
    BoxColour.teal => (0xFFC9EEE7, 0xFF1C413C),
    BoxColour.green => (0xFFD9F0CB, 0xFF294022),
    BoxColour.grey => (0xFFE4E1DC, 0xFF383633),
  };
  return Color(brightness == Brightness.light ? light : dark);
}

/// A box colour as a dark shade, for a code panel, so the coloured code
/// stays easy to read.
Color codePanelColour(BoxColour colour) => Color(switch (colour) {
  BoxColour.yellow => 0xFF2A2716,
  BoxColour.orange => 0xFF2C2117,
  BoxColour.red => 0xFF2C1A1A,
  BoxColour.pink => 0xFF2A1A25,
  BoxColour.purple => 0xFF221D2E,
  BoxColour.blue => 0xFF17212D,
  BoxColour.teal => 0xFF152725,
  BoxColour.green => 0xFF1A2617,
  BoxColour.grey => 0xFF282828,
});

/// The colours, with their names, for menus.
const boxColours = [
  (BoxColour.yellow, 'Yellow'),
  (BoxColour.orange, 'Orange'),
  (BoxColour.red, 'Red'),
  (BoxColour.pink, 'Pink'),
  (BoxColour.purple, 'Purple'),
  (BoxColour.blue, 'Blue'),
  (BoxColour.teal, 'Teal'),
  (BoxColour.green, 'Green'),
  (BoxColour.grey, 'Grey'),
];
