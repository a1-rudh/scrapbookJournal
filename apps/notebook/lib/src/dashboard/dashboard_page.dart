import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import '../trash/trash_messages.dart';
import '../trash/trash_notebook_dialog.dart';
import '../trash/trash_page.dart';
import '../trash/trash_reminder.dart';
import 'dashboard_controller.dart';
import 'notebook_card.dart';
import 'notebook_name_dialog.dart';
import 'notebook_page.dart';

/// The home page: the notebook cards, or the archived ones (PN-UI-001).
class DashboardPage extends StatefulWidget {
  const DashboardPage({required this.data, super.key});

  final AppData data;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final _controller = DashboardController(widget.data);
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(Notebook notebook) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => NotebookPage(data: widget.data, notebook: notebook),
    ),
  );

  Future<void> _openTrash() => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => TrashPage(data: widget.data)),
  );

  Future<void> _create() async {
    final name = await askForNotebookName(
      context,
      title: 'New notebook',
      action: 'Create',
    );
    if (name != null) await _controller.create(name);
  }

  Future<void> _rename(Notebook notebook) async {
    final name = await askForNotebookName(
      context,
      title: 'Rename notebook',
      action: 'Rename',
      initialName: notebook.name,
    );
    if (name != null) await _controller.rename(notebook, name);
  }

  Future<void> _archive(Notebook notebook) async {
    await _controller.archive(notebook);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('"${notebook.name}" archived'),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => _controller.restore(notebook),
          ),
        ),
      );
  }

  /// Asks which entries go with the notebook, then moves them to the trash
  /// (PN-DAT-009).
  Future<void> _trash(Notebook notebook) async {
    final data = widget.data;
    final entries = await data.entriesIn(notebook.id);
    if (!mounted) return;
    final ticked = await askWhatToTrash(
      context,
      notebook: notebook,
      entries: entries,
    );
    if (ticked == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    await data.trashNotebook(notebook.id, entries: ticked);
    showMovedToTrash(messenger, data, id: notebook.id, what: notebook.name);
  }

  Future<void> _act(Notebook notebook, NotebookAction action) =>
      switch (action) {
        NotebookAction.rename => _rename(notebook),
        NotebookAction.togglePin => _controller.togglePin(notebook),
        NotebookAction.archive => _archive(notebook),
        NotebookAction.restore => _controller.restore(notebook),
        NotebookAction.trash => _trash(notebook),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final shown = _showArchived ? _controller.archived : _controller.active;
      // The header scrolls with the cards, so it can't crowd them out on a
      // small screen or with large text.
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _header()),
          if (!_showArchived)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverToBoxAdapter(
                child: TrashReminder(data: widget.data),
              ),
            ),
          if (shown.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: _empty())
          else
            _cards(shown),
        ],
      );
    },
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
    child: PageHeader(
      title: _showArchived ? 'Archived notebooks' : 'My notebooks',
      actions: [
        TextButton.icon(
          onPressed: () => setState(() => _showArchived = !_showArchived),
          icon: Icon(_showArchived ? Icons.arrow_back : Icons.archive_outlined),
          label: Text(
            _showArchived
                ? 'Back to my notebooks'
                : 'Archived (${_controller.archived.length})',
          ),
        ),
        if (!_showArchived)
          TextButton.icon(
            onPressed: _openTrash,
            icon: const Icon(Icons.delete_outline),
            label: Text('Trash (${_controller.trashCount})'),
          ),
        if (!_showArchived)
          FilledButton.icon(
            onPressed: _create,
            icon: const Icon(Icons.add),
            label: const Text('New notebook'),
          ),
      ],
    ),
  );

  Widget _empty() => _showArchived
      ? const EmptyPage(
          icon: Icons.archive_outlined,
          title: 'Nothing archived',
          message: 'Archive a notebook to hide it here without losing it.',
        )
      : const EmptyPage(
          icon: Icons.post_add_outlined,
          title: 'Your notebooks will appear here',
          message: 'Press New notebook to make your first one.',
        );

  Widget _cards(List<Notebook> notebooks) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(24, 12, 24, 96),
    sliver: SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 210,
        mainAxisExtent: 250,
        mainAxisSpacing: 24,
        crossAxisSpacing: 24,
      ),
      itemCount: notebooks.length,
      itemBuilder: (_, index) {
        final notebook = notebooks[index];
        return NotebookCard(
          key: ValueKey(notebook.id),
          notebook: notebook,
          onOpen: () => _open(notebook),
          onAction: (action) => _act(notebook, action),
        );
      },
    ),
  );
}
