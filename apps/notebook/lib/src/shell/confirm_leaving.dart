import 'package:material_ui/material_ui.dart';

/// Asks before unsaved writing is thrown away. True means leave anyway.
Future<bool> confirmLeaving(BuildContext context) async {
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Leave without saving?'),
      content: const Text('What you changed on this page will be lost.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Leave'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Keep writing'),
        ),
      ],
    ),
  );
  return leave ?? false;
}
