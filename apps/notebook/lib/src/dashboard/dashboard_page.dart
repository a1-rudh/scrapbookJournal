import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../collections/collection_page.dart';
import '../collections/collection_picker.dart';
import '../collections/collections_page.dart';
import '../covers/cover_dialog.dart';
import '../data/app_data.dart';
import '../documents/document_actions.dart';
import '../documents/document_shelf.dart';
import '../journal/entry_editor_page.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import '../trash/trash_messages.dart';
import '../trash/trash_page.dart';
import '../trash/trash_reminder.dart';
import 'dashboard_controller.dart';
import 'draggable_card.dart';
import 'notebook_actions.dart';
import 'notebook_card.dart';
import 'notebook_name_dialog.dart';
import 'shelves.dart';

/// The home page, as shelves (PN-UI-001, owner's choices of 2026-12-25 and
/// 2027-01-01): the newest journal entries in no notebook or collection, the
/// documents in no notebook, the recent collections, and the notebooks. Or the
/// archived notebooks.
class DashboardPage extends StatefulWidget {
  const DashboardPage({required this.data, this.onSeeJournal, super.key});

  final AppData data;

  /// Opens the Journal tab, for "See all" on the journal shelf.
  final VoidCallback? onSeeJournal;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  static const _side = 24.0;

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

  Future<void> _createCollection() async {
    final name = await askForNotebookName(
      context,
      title: 'New collection',
      action: 'Create',
    );
    if (name != null) await _controller.createCollection(name);
  }

  Future<void> _trashEntry(JournalEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    await widget.data.trashEntry(entry.id);
    showMovedToTrash(
      messenger,
      widget.data,
      id: entry.id,
      what: entryLabel(entry),
    );
  }

  Future<void> _act(Notebook notebook, NotebookAction action) =>
      switch (action) {
        NotebookAction.moveEarlier => _controller.moveBy(notebook, -1),
        NotebookAction.moveLater => _controller.moveBy(notebook, 1),
        _ => actOnNotebook(context, widget.data, notebook, action),
      };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      // The header scrolls with the shelves, so it can't crowd them out on a
      // small screen or with large text.
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _header()),
          if (_showArchived) ..._archivedShelf() else ..._shelves(),
        ],
      );
    },
  );

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(_side, 16, _side, 8),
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

  List<Widget> _archivedShelf() {
    final notebooks = _controller.archived;
    if (notebooks.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyPage(
            icon: Icons.archive_outlined,
            title: 'Nothing archived',
            message: 'Archive a notebook to hide it here without losing it.',
          ),
        ),
      ];
    }
    return [_grid(notebooks, canDrag: false)];
  }

  List<Widget> _shelves() {
    final entries = _controller.looseEntries;
    final documents = _controller.looseDocuments;
    final collections = _controller.recentCollections;
    final notebooks = _controller.shelf;
    if (_controller.isLoaded &&
        entries.isEmpty &&
        documents.isEmpty &&
        collections.isEmpty &&
        _controller.active.isEmpty) {
      return [
        _padded(TrashReminder(data: widget.data)),
        _padded(_documentsHeading()),
        _padded(_collectionsHeading(hasAny: false)),
        const SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyPage(
            icon: Icons.post_add_outlined,
            title: 'Your notebooks will appear here',
            message: 'Press New notebook to make your first one.',
          ),
        ),
      ];
    }
    return [
      _padded(TrashReminder(data: widget.data)),
      if (entries.isNotEmpty) ...[
        _padded(
          ShelfHeading(
            title: 'Journal entries',
            actions: [
              if (widget.onSeeJournal case final onSeeJournal?)
                TextButton(
                  onPressed: onSeeJournal,
                  child: const Text('See all'),
                ),
            ],
          ),
        ),
        _padded(
          ShelfRow(
            height: entries.any((entry) => entry.cover != null)
                ? EntryTile.heightWithCovers
                : EntryTile.height,
            children: [
              for (final entry in entries)
                EntryTile(
                  key: ValueKey(entry.id),
                  entry: entry,
                  pages: widget.data.pages,
                  onTap: () =>
                      openEntryEditor(context, widget.data, entry: entry),
                  onCover: canChangeCover(widget.data, entry.cover)
                      ? () => changeEntryCover(context, widget.data, entry)
                      : null,
                  onCollections: () => chooseCollectionsFor(
                    context,
                    widget.data,
                    item: entry.id,
                    what: entryLabel(entry),
                  ),
                  onTrash: () => _trashEntry(entry),
                ),
            ],
          ),
        ),
      ],
      _padded(_documentsHeading()),
      if (documents.isNotEmpty)
        _padded(DocumentShelf(data: widget.data, documents: documents)),
      _padded(_collectionsHeading(hasAny: collections.isNotEmpty)),
      if (collections.isNotEmpty)
        _padded(
          ShelfRow(
            height: 110,
            children: [
              for (final collection in collections)
                CollectionTile(
                  key: ValueKey(collection.id),
                  collection: collection,
                  onTap: () => openCollection(context, widget.data, collection),
                ),
            ],
          ),
        ),
      _padded(const ShelfHeading(title: 'Notebooks')),
      if (notebooks.isEmpty)
        _padded(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              _controller.active.isEmpty
                  ? 'Press New notebook to make your first one.'
                  : 'Notebooks in a collection are inside it. Pin one to keep '
                        'it here too.',
            ),
          ),
        )
      else
        _grid(notebooks, canDrag: true),
      const SliverToBoxAdapter(child: SizedBox(height: 96)),
    ];
  }

  Widget _documentsHeading() => ShelfHeading(
    title: 'Documents',
    actions: [
      TextButton.icon(
        onPressed: () => unawaited(startDocument(context, widget.data)),
        icon: const Icon(Icons.add),
        label: const Text('New document'),
      ),
    ],
  );

  Widget _collectionsHeading({required bool hasAny}) => ShelfHeading(
    title: 'Recent collections',
    actions: [
      TextButton.icon(
        onPressed: _createCollection,
        icon: const Icon(Icons.add),
        label: const Text('New collection'),
      ),
      if (hasAny)
        TextButton(
          onPressed: () => openAllCollections(context, widget.data),
          child: const Text('See all'),
        ),
    ],
  );

  Widget _padded(Widget child) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: _side),
    sliver: SliverToBoxAdapter(child: child),
  );

  Widget _grid(List<Notebook> notebooks, {required bool canDrag}) =>
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(_side, 12, _side, 24),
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
            final group = canDrag ? _controller.groupOf(notebook) : const [];
            final place = group.indexWhere((n) => n.id == notebook.id);
            final card = NotebookCard(
              notebook: notebook,
              data: widget.data,
              onOpen: () => openNotebook(context, widget.data, notebook),
              onAction: (action) => _act(notebook, action),
              canMoveEarlier: canDrag && place > 0,
              canMoveLater: canDrag && place < group.length - 1,
            );
            if (!canDrag) {
              return KeyedSubtree(key: ValueKey(notebook.id), child: card);
            }
            return LayoutBuilder(
              key: ValueKey(notebook.id),
              builder: (context, constraints) => DraggableCard(
                notebook: notebook,
                size: constraints.biggest,
                onDropped: (dropped) => _controller.moveTo(dropped, notebook),
                child: card,
              ),
            );
          },
        ),
      );
}
