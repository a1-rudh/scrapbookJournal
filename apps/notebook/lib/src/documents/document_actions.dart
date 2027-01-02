import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../dashboard/notebook_name_dialog.dart';
import '../data/app_data.dart';
import '../trash/trash_messages.dart';
import 'document_editor_page.dart';

/// Opens a document at its first page. One just made ([isNew]) is ready for
/// writing.
Future<void> openDocument(
  BuildContext context,
  AppData data,
  Document document, {
  bool isNew = false,
}) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) =>
        DocumentEditorPage(data: data, document: document, isNew: isNew),
  ),
);

/// Asks for a title, makes a document with one empty page and opens it. It
/// goes in the notebook with [notebookId], if one is given.
Future<void> startDocument(
  BuildContext context,
  AppData data, {
  EntityId? notebookId,
}) async {
  final title = await askForNotebookName(
    context,
    title: 'New document',
    action: 'Create',
  );
  if (title == null) return;
  final document = await data.createDocument(title, notebookId: notebookId);
  if (context.mounted) {
    await openDocument(context, data, document, isNew: true);
  }
}

Future<void> renameDocument(
  BuildContext context,
  AppData data,
  Document document,
) async {
  final title = await askForNotebookName(
    context,
    title: 'Rename document',
    action: 'Rename',
    initialName: document.title,
  );
  if (title != null) await data.saveDocument(document.rename(title));
}

/// Asks which notebook a document goes in, and puts it there (PN-DOC-012).
Future<void> moveDocument(
  BuildContext context,
  AppData data,
  Document document,
) async {
  final notebooks = await data.notebooks.list();
  final inside = document.notebookId;
  // It can be in an archived notebook. Show that one too, so that it is clear
  // where the document is.
  final current = inside == null ? null : await data.notebooks.find(inside);
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final chosen = await showDialog<({Notebook? notebook})>(
    context: context,
    builder: (context) => _ChoiceDialog(
      title: 'Move "${document.title}"',
      choices: [
        (
          label: 'No notebook',
          detail: null,
          icon: Icons.home_outlined,
          isNow: current == null,
          choose: () => Navigator.pop(context, (notebook: null)),
        ),
        for (final notebook in [
          ...notebooks,
          if (current != null && current.isArchived) current,
        ])
          (
            label: notebook.name,
            detail: notebook.isArchived ? 'Archived' : null,
            icon: Icons.auto_stories_outlined,
            isNow: notebook.id == current?.id,
            choose: () => Navigator.pop(context, (notebook: notebook)),
          ),
      ],
    ),
  );
  if (chosen == null || chosen.notebook?.id == current?.id) return;
  await data.saveDocument(document.moveTo(chosen.notebook?.id));
  final place = switch (chosen.notebook) {
    null => 'to the home page',
    final notebook => 'to "${notebook.name}"',
  };
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('"${document.title}" moved $place')));
}

/// Moves a document with its pages to the trash, with Undo (PN-DOC-013).
Future<void> trashDocument(
  BuildContext context,
  AppData data,
  Document document,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await data.trashDocument(document.id);
  showMovedToTrash(messenger, data, id: document.id, what: document.title);
}

/// Asks which other document a page of [from] goes to (PN-DOC-008). Null means
/// the owner cancelled.
Future<Document?> askForOtherDocument(
  BuildContext context,
  AppData data, {
  required Document from,
}) async {
  final all = await data.documents.list();
  final names = {
    for (final notebook in [
      ...await data.notebooks.list(),
      ...await data.notebooks.list(archived: true),
    ])
      notebook.id: notebook.name,
  };
  if (!context.mounted) return null;
  return showDialog<Document>(
    context: context,
    builder: (context) => _ChoiceDialog(
      title: 'Move the page to\u2026',
      whenEmpty: 'There is no other document yet.',
      choices: [
        for (final (:document, pageCount: _, changedAt: _, firstPage: _) in all)
          if (document.id != from.id)
            (
              label: document.title,
              detail: names[document.notebookId] ?? 'No notebook',
              icon: Icons.article_outlined,
              isNow: false,
              choose: () => Navigator.pop(context, document),
            ),
      ],
    ),
  );
}

typedef _Choice = ({
  String label,
  String? detail,
  IconData icon,
  bool isNow,
  VoidCallback choose,
});

/// A list to choose one thing from, by pressing it.
class _ChoiceDialog extends StatelessWidget {
  const _ChoiceDialog({
    required this.title,
    required this.choices,
    this.whenEmpty = '',
  });

  final String title;
  final List<_Choice> choices;
  final String whenEmpty;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis),
    scrollable: true,
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (choices.isEmpty) Text(whenEmpty),
          for (final choice in choices)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(choice.icon),
              title: Text(
                choice.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: choice.detail == null ? null : Text(choice.detail!),
              selected: choice.isNow,
              trailing: choice.isNow
                  ? const Icon(Icons.check, semanticLabel: 'It is here now')
                  : null,
              onTap: choice.choose,
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}
