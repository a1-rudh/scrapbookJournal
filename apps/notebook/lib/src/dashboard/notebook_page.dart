import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../documents/document_actions.dart';
import '../documents/document_shelf.dart';
import '../journal/entry_editor_page.dart';
import '../journal/entry_list.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import '../templates/template_picker.dart';
import 'shelves.dart';

/// An open notebook: its documents in a row at the top, above the journal
/// entries in it (owner's choice of 2027-01-01).
class NotebookPage extends StatefulWidget {
  const NotebookPage({required this.data, required this.notebook, super.key});

  final AppData data;
  final Notebook notebook;

  @override
  State<NotebookPage> createState() => _NotebookPageState();
}

class _NotebookPageState extends State<NotebookPage> {
  List<DocumentSummary> _documents = const [];

  @override
  void initState() {
    super.initState();
    widget.data.addListener(_load);
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.data.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final documents = await widget.data.documents.list(
      notebookId: widget.notebook.id,
    );
    if (mounted) setState(() => _documents = documents);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final notebook = widget.notebook;
    return Scaffold(
      appBar: AppBar(title: const Text('Notebook')),
      body: SafeArea(
        top: false,
        child: EntryList(
          data: data,
          notebookId: notebook.id,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                title: notebook.name,
                actions: [
                  // An archived notebook can be read, but not added to.
                  if (!notebook.isArchived) ...[
                    TemplateButton(data: data, notebookId: notebook.id),
                    _documentButton(context),
                    FilledButton.icon(
                      onPressed: () => openEntryEditor(
                        context,
                        data,
                        notebookId: notebook.id,
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('New entry'),
                    ),
                  ],
                ],
              ),
              if (_documents.isNotEmpty) ...[
                const ShelfHeading(title: 'Documents'),
                DocumentShelf(data: data, documents: _documents),
              ],
            ],
          ),
          empty: _documents.isNotEmpty
              ? const SizedBox.shrink()
              : EmptyPage(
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

  /// On a phone it is only an icon, like the Templates button, so that the
  /// buttons fit on one line.
  Widget _documentButton(BuildContext context) {
    void start() => unawaited(
      startDocument(context, widget.data, notebookId: widget.notebook.id),
    );
    const icon = Icon(Icons.article_outlined);
    return TemplateButton.isShort(context)
        ? IconButton.outlined(
            onPressed: start,
            tooltip: 'New document',
            icon: icon,
          )
        : OutlinedButton.icon(
            onPressed: start,
            icon: icon,
            label: const Text('New document'),
          );
  }
}
