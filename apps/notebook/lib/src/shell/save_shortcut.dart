import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Saves with Ctrl+Enter from anywhere inside [child] (PN-GEN-010).
class SaveShortcut extends StatelessWidget {
  const SaveShortcut({required this.onSave, required this.child, super.key});

  final VoidCallback onSave;
  final Widget child;

  /// Whether to mention the shortcut. Phones rarely have a Ctrl key.
  static bool isWorthShowing(BuildContext context) =>
      switch (Theme.of(context).platform) {
        TargetPlatform.windows ||
        TargetPlatform.linux ||
        TargetPlatform.macOS => true,
        _ => false,
      };

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(
        LogicalKeyboardKey.enter,
        control: true,
        includeRepeats: false,
      ): onSave,
    },
    // Keeps the keyboard's attention in here after a click on a button or an
    // empty spot. Without it, the shortcut would only work in a text box.
    child: FocusScope(autofocus: true, child: child),
  );
}
