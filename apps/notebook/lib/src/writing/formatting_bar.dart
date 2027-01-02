import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../shell/save_shortcut.dart';
import 'writing_controller.dart';

/// The buttons for bold, headings, lists and so on (owner's choice of
/// 2027-01-02). It shows while a box with formatting is being written in.
///
/// On a phone it sits on top of the keyboard and scrolls sideways.
class FormattingBar extends StatelessWidget {
  const FormattingBar({required this.writingIn, super.key});

  /// The box being written in, or null for none.
  final ValueNotifier<WritingController?> writingIn;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: writingIn,
    builder: (context, writing, _) => writing == null
        ? const SizedBox.shrink()
        : Material(
            color: Theme.of(context).colorScheme.surfaceContainer,
            // Pressing a button must leave the cursor in the box.
            child: ExcludeFocus(
              child: ListenableBuilder(
                listenable: writing,
                builder: (context, _) => _buttons(context, writing),
              ),
            ),
          ),
  );

  Widget _buttons(BuildContext context, WritingController writing) {
    final marks = writing.marks;
    final line = writing.line;
    final hasKeyboard = SaveShortcut.isWorthShowing(context);

    Widget button(
      String name,
      Widget icon,
      VoidCallback? onPressed, {
      bool? isOn,
      String? keys,
    }) => IconButton(
      tooltip: hasKeyboard && keys != null ? '$name ($keys)' : name,
      icon: icon,
      isSelected: isOn,
      style: isOn ?? false
          ? IconButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
              foregroundColor: Theme.of(context)
                  .colorScheme
                  .onSecondaryContainer,
            )
          : null,
      onPressed: onPressed,
    );
    Widget mark(String name, IconData icon, TextMark mark, [String? keys]) =>
        button(
          name,
          Icon(icon),
          () => writing.toggleMark(mark),
          isOn: marks.contains(mark),
          keys: keys,
        );
    Widget kind(String name, Widget icon, LineKind kind) => button(
      name,
      icon,
      () => writing.toggleKind(kind),
      isOn: line.kind == kind,
    );
    Widget letter(String text) => SizedBox.square(
      dimension: 24,
      child: Center(
        child: Text(
          text,
          textScaler: TextScaler.noScaling,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    );
    const gap = SizedBox(
      height: 28,
      child: VerticalDivider(width: 12, indent: 2, endIndent: 2),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          mark('Bold', Icons.format_bold, TextMark.bold, 'Ctrl+B'),
          mark('Italic', Icons.format_italic, TextMark.italic, 'Ctrl+I'),
          mark(
            'Underline',
            Icons.format_underlined,
            TextMark.underline,
            'Ctrl+U',
          ),
          mark(
            'Strikethrough',
            Icons.format_strikethrough,
            TextMark.strikethrough,
          ),
          gap,
          kind('Checklist', const Icon(Icons.checklist), LineKind.check),
          kind(
            'Bullet list',
            const Icon(Icons.format_list_bulleted),
            LineKind.bullet,
          ),
          kind(
            'Numbered list',
            const Icon(Icons.format_list_numbered),
            LineKind.numbered,
          ),
          button(
            'Move left',
            const Icon(Icons.format_indent_decrease),
            line.indent > 0 ? () => writing.indent(-1) : null,
            keys: 'Shift+Tab',
          ),
          button(
            'Move right',
            const Icon(Icons.format_indent_increase),
            line.indent < LineFormat.maxIndent ? () => writing.indent(1) : null,
            keys: 'Tab',
          ),
          gap,
          kind('Large heading', letter('H1'), LineKind.heading1),
          kind('Heading', letter('H2'), LineKind.heading2),
          kind('Small heading', letter('H3'), LineKind.heading3),
          kind('Quote', const Icon(Icons.format_quote), LineKind.quote),
          gap,
          button(
            'Undo',
            const Icon(Icons.undo),
            writing.canUndo ? writing.undo : null,
            keys: 'Ctrl+Z',
          ),
          button(
            'Redo',
            const Icon(Icons.redo),
            writing.canRedo ? writing.redo : null,
            keys: 'Ctrl+Y',
          ),
        ],
      ),
    );
  }
}
