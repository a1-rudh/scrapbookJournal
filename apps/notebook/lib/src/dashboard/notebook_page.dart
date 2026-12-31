import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/entry_editor_page.dart';
import '../journal/entry_list.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import '../templates/template_picker.dart';

/// An open notebook: the journal entries in it.
class NotebookPage extends StatelessWidget {
  const NotebookPage({required this.data, required this.notebook, super.key});

  final AppData data;
  final Notebook notebook;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Notebook')),
    body: SafeArea(
      top: false,
      child: EntryList(
        data: data,
        notebookId: notebook.id,
        header: PageHeader(
          title: notebook.name,
          actions: [
            // An archived notebook can be read, but not added to.
            if (!notebook.isArchived) ...[
              TemplateButton(data: data, notebookId: notebook.id),
              FilledButton.icon(
                onPressed: () =>
                    openEntryEditor(context, data, notebookId: notebook.id),
                icon: const Icon(Icons.add),
                label: const Text('New entry'),
              ),
            ],
          ],
        ),
        empty: EmptyPage(
          icon: Icons.auto_stories_outlined,
          title: 'This notebook is empty',
          message: notebook.isArchived
              ? 'Restore it to add entries.'
              : 'Press New entry to write the first page.',
        ),
      ),
    ),
  );
}
