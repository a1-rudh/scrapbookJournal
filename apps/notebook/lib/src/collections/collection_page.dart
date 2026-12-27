import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../covers/cover_dialog.dart';
import '../dashboard/notebook_actions.dart';
import '../dashboard/notebook_card.dart';
import '../dashboard/notebook_name_dialog.dart';
import '../dashboard/shelves.dart';
import '../data/app_data.dart';
import '../journal/entry_card.dart';
import '../journal/entry_editor_page.dart';
import '../shell/empty_page.dart';
import '../shell/page_header.dart';
import '../trash/trash_messages.dart';
import 'collection_picker.dart';

/// Opens a collection's page, and remembers that it was opened, for "Recent
/// collections".
Future<void> openCollection(
  BuildContext context,
  AppData data,
  Collection collection,
) {
  unawaited(data.openedCollection(collection.id));
  return Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => CollectionPage(data: data, collection: collection),
    ),
  );
}

/// An open collection: its notebooks as cards and its entries (PN-UI-006).
class CollectionPage extends StatefulWidget {
  const CollectionPage({
    required this.data,
    required this.collection,
    super.key,
  });

  final AppData data;
  final Collection collection;

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

enum _CollectionAction { rename, trash }

class _CollectionPageState extends State<CollectionPage> {
  static const _side = 24.0;
  static const _maxEntryWidth = 760.0;

  late Collection _collection = widget.collection;
  List<Notebook> _notebooks = const [];
  List<JournalEntry> _entries = const [];
  Map<EntityId, Tag> _tags = const {};
  bool _isLoaded = false;

  AppData get _data => widget.data;

  @override
  void initState() {
    super.initState();
    _data.addListener(_load);
    unawaited(_load());
  }

  @override
  void dispose() {
    _data.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final collections = _data.collections;
    final id = widget.collection.id;
    final collection = await collections.find(id);
    final notebooks = await collections.notebooksIn(id);
    final entries = await collections.entriesIn(id);
    final tags = {for (final tag in await _data.tags.list()) tag.id: tag};
    if (!mounted) return;
    // It went to the trash, perhaps from another page.
    if (collection == null) return Navigator.pop(context);
    setState(() {
      _collection = collection;
      _notebooks = notebooks;
      _entries = entries;
      _tags = tags;
      _isLoaded = true;
    });
  }

  Future<void> _act(_CollectionAction action) async {
    switch (action) {
      case _CollectionAction.rename:
        final name = await askForNotebookName(
          context,
          title: 'Rename collection',
          action: 'Rename',
          initialName: _collection.name,
        );
        if (name != null) await _data.saveCollection(_collection.rename(name));
      case _CollectionAction.trash:
        final messenger = ScaffoldMessenger.of(context);
        final collection = _collection;
        await _data.trashCollection(collection.id);
        showMovedToTrash(
          messenger,
          _data,
          id: collection.id,
          what: collection.name,
        );
    }
  }

  Future<void> _trashEntry(JournalEntry entry) async {
    final messenger = ScaffoldMessenger.of(context);
    await _data.trashEntry(entry.id);
    showMovedToTrash(messenger, _data, id: entry.id, what: entryLabel(entry));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Collection'),
      actions: [
        PopupMenuButton<_CollectionAction>(
          tooltip: 'Options for this collection',
          onSelected: _act,
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: _CollectionAction.rename,
              child: Row(
                children: [
                  Icon(Icons.edit_outlined, size: 20),
                  SizedBox(width: 12),
                  Text('Rename'),
                ],
              ),
            ),
            PopupMenuItem(
              value: _CollectionAction.trash,
              child: Row(
                children: [
                  Icon(Icons.delete_outline, size: 20),
                  SizedBox(width: 12),
                  Text('Move to trash'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: SafeArea(
      top: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final entrySide = max(
            _side,
            (constraints.maxWidth - _maxEntryWidth) / 2,
          );
          return CustomScrollView(
            slivers: [
              _padded(
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: PageHeader(title: _collection.name, actions: const []),
                ),
              ),
              if (_isLoaded && _notebooks.isEmpty && _entries.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyPage(
                    icon: Icons.collections_bookmark_outlined,
                    title: 'This collection is empty',
                    message:
                        'Use "Add to collections" in the menu of a notebook '
                        'or an entry to put it here.',
                  ),
                ),
              if (_notebooks.isNotEmpty) ...[
                _padded(const ShelfHeading(title: 'Notebooks')),
                _notebookGrid(),
              ],
              if (_entries.isNotEmpty) ...[
                _padded(const ShelfHeading(title: 'Entries')),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(entrySide, 8, entrySide, 0),
                  sliver: SliverList.separated(
                    itemCount: _entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final entry = _entries[index];
                      return EntryCard(
                        key: ValueKey(entry.id),
                        entry: entry,
                        pages: _data.pages,
                        notebookName: null,
                        tags: [for (final id in entry.tagIds) ?_tags[id]],
                        onTap: () =>
                            openEntryEditor(context, _data, entry: entry),
                        onTrash: () => _trashEntry(entry),
                        onCover: canChangeCover(_data, entry.cover)
                            ? () => changeEntryCover(context, _data, entry)
                            : null,
                        onCollections: () => chooseCollectionsFor(
                          context,
                          _data,
                          item: entry.id,
                          what: entryLabel(entry),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ],
          );
        },
      ),
    ),
  );

  Widget _padded(Widget child) => SliverPadding(
    padding: const EdgeInsets.symmetric(horizontal: _side),
    sliver: SliverToBoxAdapter(child: child),
  );

  Widget _notebookGrid() => SliverPadding(
    padding: const EdgeInsets.fromLTRB(_side, 12, _side, 12),
    sliver: SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 210,
        mainAxisExtent: 250,
        mainAxisSpacing: 24,
        crossAxisSpacing: 24,
      ),
      itemCount: _notebooks.length,
      itemBuilder: (context, index) {
        final notebook = _notebooks[index];
        return NotebookCard(
          key: ValueKey(notebook.id),
          notebook: notebook,
          data: _data,
          onOpen: () => openNotebook(context, _data, notebook),
          onAction: (action) => actOnNotebook(context, _data, notebook, action),
        );
      },
    ),
  );
}
