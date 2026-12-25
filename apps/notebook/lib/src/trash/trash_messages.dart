import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/post_it.dart';

/// What to call an entry in a message or a list: its title, its PostIt name,
/// or the start of its writing.
String entryLabel(JournalEntry entry) {
  if (entry.title.isNotEmpty) return entry.title;
  if (postItName(entry) case final postIt?) return postIt;
  final firstLine = entry.text.trim().split('\n').first.trim();
  if (firstLine.isEmpty) return 'Untitled entry';
  return firstLine.length > 40 ? '${firstLine.substring(0, 40)}...' : firstLine;
}

/// Says that [what] went to the trash, with a button to bring it back.
void showMovedToTrash(
  ScaffoldMessengerState messenger,
  AppData data, {
  required EntityId id,
  required String what,
}) => messenger
  ..hideCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      content: Text('"$what" moved to the trash'),
      persist: false,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => data.restoreFromTrash(id),
      ),
    ),
  );

/// Asks before everything in the trash is deleted for good. True means yes.
Future<bool> confirmEmptyTrash(BuildContext context) => confirmDeleteForever(
  context,
  title: 'Empty the trash?',
  message:
      'Everything in the trash will be deleted forever. '
      "This can't be undone.",
  action: 'Empty trash',
);

/// Asks before something is deleted for good (PN-HIS-012). True means yes.
Future<bool> confirmDeleteForever(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;
