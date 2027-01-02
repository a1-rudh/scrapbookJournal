import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../shell/empty_page.dart';
import 'trash_messages.dart';

/// The notebooks, entries, documents and so on in the trash, the latest first
/// (PN-UI-014). Each can be restored or deleted for good.
class TrashPage extends StatefulWidget {
  const TrashPage({required this.data, super.key});

  final AppData data;

  @override
  State<TrashPage> createState() => _TrashPageState();
}

class _TrashPageState extends State<TrashPage> {
  static const _maxWidth = 760.0;

  List<TrashedItem> _items = const [];
  bool _isLoaded = false;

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
    final items = await widget.data.trash.list();
    if (!mounted) return;
    setState(() {
      _items = items;
      _isLoaded = true;
    });
  }

  static String _name(TrashedItem item) =>
      item.notebook?.name ??
      item.collection?.name ??
      item.template?.name ??
      switch ((item.page, item.document)) {
        (final page?, _) => page.title.isEmpty ? 'Untitled page' : page.title,
        (_, final document?) => document.title,
        _ => entryLabel(item.entry!),
      };

  /// What went to the trash with a notebook, such as "2 entries and 1
  /// document", or an empty text for nothing.
  static String _withIt(TrashedItem item) => [
    if (item.entryCount > 0)
      item.entryCount == 1 ? '1 entry' : '${item.entryCount} entries',
    if (item.documentCount > 0)
      item.documentCount == 1
          ? '1 document'
          : '${item.documentCount} documents',
  ].join(' and ');

  Future<void> _restore(TrashedItem item) async {
    final messenger = ScaffoldMessenger.of(context);
    await widget.data.restoreFromTrash(item.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('"${_name(item)}" restored')));
  }

  Future<void> _deleteForever(TrashedItem item) async {
    final withIt = _withIt(item);
    final pages = item.pageCount;
    final isSure = await confirmDeleteForever(
      context,
      title: 'Delete "${_name(item)}" forever?',
      message: [
        if (withIt.isNotEmpty) '$withIt deleted with it will go too.',
        if (pages > 0)
          pages == 1
              ? 'Its page will go too.'
              : 'Its $pages pages will go too.',
        if (item.collection != null)
          'The notebooks and entries in it stay where they are.',
        if (item.template != null) 'Entries that started from it stay.',
        "This can't be undone.",
      ].join(' '),
      action: 'Delete forever',
    );
    if (isSure) await widget.data.deleteForever(item.id);
  }

  Future<void> _empty() async {
    if (await confirmEmptyTrash(context)) await widget.data.emptyTrash();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Trash'),
      actions: [
        if (_items.isNotEmpty)
          TextButton.icon(
            onPressed: _empty,
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Empty trash'),
          ),
        const SizedBox(width: 16),
      ],
    ),
    body: SafeArea(
      top: false,
      child: !_isLoaded
          ? const SizedBox.shrink()
          : _items.isEmpty
          ? const EmptyPage(
              icon: Icons.delete_outline,
              title: 'The trash is empty',
              message:
                  'Deleted notebooks, entries and documents stay here until you '
                  'delete them forever.',
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final side = max(16.0, (constraints.maxWidth - _maxWidth) / 2);
                return ListView.separated(
                  padding: EdgeInsets.fromLTRB(side, 16, side, 32),
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) => _tile(_items[index]),
                );
              },
            ),
    ),
  );

  Widget _tile(TrashedItem item) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(item.trashedAt.toLocal());
    final withIt = _withIt(item);
    final pages = item.pageCount;
    final isNotebook = item.notebook != null;
    final (icon, kind) = isNotebook
        ? (Icons.auto_stories_outlined, 'Notebook')
        : item.collection != null
        ? (Icons.collections_bookmark_outlined, 'Collection')
        : item.template != null
        ? (Icons.dashboard_customize_outlined, 'Template')
        : item.page != null
        ? (Icons.insert_drive_file_outlined, 'Page')
        : item.document != null
        ? (Icons.article_outlined, 'Document')
        : (Icons.description_outlined, 'Entry');
    return Card(
      key: ValueKey(item.id),
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: Icon(icon, semanticLabel: kind),
        title: Text(_name(item), maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [
            'Deleted $date',
            if (item.template != null) 'Template',
            if (item.page != null)
              'Page of "${item.document!.title}"'
            else if (item.document != null)
              'Document with ${pages == 1 ? '1 page' : '$pages pages'}',
            if (withIt.isNotEmpty) 'with $withIt',
          ].join(' \u00b7 '),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              onPressed: () => _restore(item),
              child: const Text('Restore'),
            ),
            IconButton(
              tooltip: 'Delete forever',
              onPressed: () => _deleteForever(item),
              icon: const Icon(Icons.delete_forever_outlined),
            ),
          ],
        ),
      ),
    );
  }
}
