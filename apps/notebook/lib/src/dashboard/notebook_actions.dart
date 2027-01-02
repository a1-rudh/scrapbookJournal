import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../collections/collection_picker.dart';
import '../covers/cover_dialog.dart';
import '../data/app_data.dart';
import '../trash/trash_messages.dart';
import '../trash/trash_notebook_dialog.dart';
import 'notebook_card.dart';
import 'notebook_name_dialog.dart';
import 'notebook_page.dart';

/// Opens a notebook's page.
Future<void> openNotebook(
  BuildContext context,
  AppData data,
  Notebook notebook,
) => Navigator.push(
  context,
  MaterialPageRoute<void>(
    builder: (_) => NotebookPage(data: data, notebook: notebook),
  ),
);

/// Does what the owner chose in a notebook card's menu, wherever the card
/// is. Moving a card is up to the page it is on.
Future<void> actOnNotebook(
  BuildContext context,
  AppData data,
  Notebook notebook,
  NotebookAction action,
) async {
  switch (action) {
    case NotebookAction.rename:
      final name = await askForNotebookName(
        context,
        title: 'Rename notebook',
        action: 'Rename',
        initialName: notebook.name,
      );
      if (name != null) await data.saveNotebook(notebook.rename(name));
    case NotebookAction.cover:
      final chosen = await askForCover(
        context,
        data,
        shapes: [
          // About the front of a card, without the spine.
          (size: const Size(180, 250), over: NameOnCover(notebook.name)),
        ],
        current: notebook.cover,
      );
      if (chosen != null) {
        await data.saveNotebook(notebook.withCover(chosen.cover));
      }
    case NotebookAction.togglePin:
      await data.saveNotebook(
        notebook.isPinned ? notebook.unpin() : notebook.pin(),
      );
    case NotebookAction.archive:
      final messenger = ScaffoldMessenger.of(context);
      await data.saveNotebook(notebook.archive());
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('"${notebook.name}" archived'),
            persist: false,
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => data.saveNotebook(notebook.restore()),
            ),
          ),
        );
    case NotebookAction.restore:
      await data.saveNotebook(notebook.restore());
    case NotebookAction.collections:
      await chooseCollectionsFor(
        context,
        data,
        item: notebook.id,
        what: notebook.name,
      );
    case NotebookAction.trash:
      await _trash(context, data, notebook);
    case NotebookAction.moveEarlier || NotebookAction.moveLater:
      break;
  }
}

/// Asks which entries and documents go with the notebook, then moves them to
/// the trash (PN-DAT-009).
Future<void> _trash(
  BuildContext context,
  AppData data,
  Notebook notebook,
) async {
  final entries = await data.entriesIn(notebook.id);
  final documents = [
    for (final summary in await data.documents.list(notebookId: notebook.id))
      summary.document,
  ];
  if (!context.mounted) return;
  final ticked = await askWhatToTrash(
    context,
    notebook: notebook,
    entries: entries,
    documents: documents,
  );
  if (ticked == null || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  await data.trashNotebook(
    notebook.id,
    entries: ticked.entries,
    documents: ticked.documents,
  );
  showMovedToTrash(messenger, data, id: notebook.id, what: notebook.name);
}
