import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notebook_core/notebook_core.dart';

import '../data/app_data.dart';
import '../journal/entry_tools.dart';
import '../journal/page_editing.dart';
import '../shell/confirm_leaving.dart';
import '../shell/empty_page.dart';
import '../shell/save_shortcut.dart';
import '../trash/trash_messages.dart';
import 'document_actions.dart';
import 'document_page_draft.dart';
import 'document_shelf.dart';
import 'page_list.dart';

/// An open document: one page at a time, with its pages as small pictures to
/// jump around (PN-DOC-005, PN-DOC-007, owner's choices of 2026-12-31 and
/// 2027-01-01).
///
/// Wide windows have the pictures beside the page. Elsewhere, a bar at the
/// bottom turns the pages and opens the pictures. Everything saves by itself.
class DocumentEditorPage extends StatefulWidget {
  const DocumentEditorPage({
    required this.data,
    required this.document,
    this.isNew = false,
    super.key,
  });

  final AppData data;
  final Document document;

  /// Whether it was just made, so that its page is ready for writing.
  final bool isNew;

  @override
  State<DocumentEditorPage> createState() => _DocumentEditorPageState();
}

class _DocumentEditorPageState extends State<DocumentEditorPage>
    with PageEditing {
  static const _listFromWidth = 900.0;
  static const _writingToolsFromWidth = 1100.0;

  late Document _document = widget.document;
  Notebook? _notebook;
  final _pages = ValueNotifier<OpenPages>((pages: const [], open: null));
  bool _isLoaded = false;

  /// The page being written, or null while there is none.
  DocumentPageDraft? _draft;

  /// Goes up with every reading, so that older results can be ignored.
  int _reading = 0;
  bool _isTurning = false;
  bool _isLeaving = false;

  /// A page just added, which is ready for writing.
  EntityId? _added;

  AppData get _data => widget.data;

  int get _index =>
      _pages.value.pages.indexWhere((page) => page.id == _draft?.id);

  @override
  void initState() {
    super.initState();
    _data.addListener(_read);
    unawaited(_read());
  }

  @override
  void dispose() {
    _data.removeListener(_read);
    _pages.dispose();
    super.dispose();
  }

  /// Reads the document and the order of its pages. If the open page is no
  /// longer in it, the one that took its place opens.
  Future<void> _read() async {
    final reading = ++_reading;
    final document = await _data.documents.find(_document.id);
    final inside = document?.notebookId;
    final notebook = inside == null ? null : await _data.notebooks.find(inside);
    final pages = await _data.documents.pagesOf(_document.id);
    if (!mounted || reading != _reading || document == null) return;
    final before = _index;
    setState(() {
      _document = document;
      _notebook = notebook;
      _isLoaded = true;
      _pages.value = (pages: pages, open: _draft?.id);
    });
    if (_draft == null ? pages.isEmpty : _index >= 0) return;
    if (pages.isEmpty) {
      setState(() {
        _draft = null;
        closeDraft();
        _pages.value = (pages: pages, open: null);
      });
    } else {
      if (widget.isNew && _draft == null) _added = pages.first.id;
      await _open(pages[before.clamp(0, pages.length - 1)].id);
    }
  }

  /// Turns to the page with [id], after saving the one that is open.
  Future<void> _open(EntityId id) async {
    if (_isTurning || id == _draft?.id) return;
    _isTurning = true;
    try {
      final next = await DocumentPageDraft.read(_data, id);
      if (next == null) return;
      // A page that is gone can't be saved any more.
      final isSaved = _index < 0 || await _saveAll();
      if (!mounted || !(isSaved || await confirmLeaving(context)) || !mounted) {
        next.dispose();
        return;
      }
      setState(() {
        _draft = next;
        openDraft(next);
        _pages.value = (pages: _pages.value.pages, open: id);
      });
    } finally {
      _isTurning = false;
    }
  }

  /// Saves the open page, with what is typed while it saves. False means that
  /// it failed.
  Future<bool> _saveAll() async {
    final draft = _draft;
    while (draft != null && !draft.isDisposed && draft.needsSaving) {
      if (!await draft.save()) return false;
    }
    return true;
  }

  void _turn(int by) {
    final pages = _pages.value.pages;
    final to = _index + by;
    if (_index >= 0 && to >= 0 && to < pages.length) {
      unawaited(_open(pages[to].id));
    }
  }

  /// Adds an empty page after the open one, and opens it.
  Future<void> _add() async {
    if (_isTurning) return;
    final page = await _data.addPage(_document.id, _index + 1);
    _added = page.id;
    await _read();
    if (mounted) await _open(page.id);
  }

  Future<void> _move(DocumentPage page, int index) async {
    // Show the new order straight away, before it is saved.
    final (:pages, :open) = _pages.value;
    final order = [
      for (final each in pages)
        if (each.id != page.id) each,
    ]..insert(index, page);
    setState(() => _pages.value = (pages: order, open: open));
    await _data.movePage(page, index);
  }

  Future<void> _act(DocumentPage page, PageAction action) async {
    final messenger = ScaffoldMessenger.of(context);
    final number = _pages.value.pages.indexWhere((p) => p.id == page.id) + 1;
    switch (action) {
      case PageAction.trash:
        if (page.id == _draft?.id && !await _saveAll()) return;
        await _data.trashPage(page.id);
        showMovedToTrash(
          messenger,
          _data,
          id: page.id,
          what: pageLabel(page, number),
        );
      case PageAction.moveToDocument:
        final to = await askForOtherDocument(context, _data, from: _document);
        if (to == null) return;
        if (page.id == _draft?.id && !await _saveAll()) return;
        await _data.movePageTo(page.id, to.id);
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(
                '"${pageLabel(page, number)}" moved to "${to.title}"',
              ),
            ),
          );
      case PageAction.moveEarlier || PageAction.moveLater:
        break;
    }
  }

  /// Saves what is left and goes back.
  Future<void> _leave() async {
    if (_isLeaving) return;
    _isLeaving = true;
    final isSaved = await _saveAll();
    if (mounted && (isSaved || await confirmLeaving(context)) && mounted) {
      Navigator.pop(context);
    }
    _isLeaving = false;
  }

  Future<void> _trash() async {
    if (_isLeaving) return;
    _isLeaving = true;
    await _saveAll();
    if (!mounted) return;
    await trashDocument(context, _data, _document);
    if (mounted) Navigator.pop(context);
  }

  /// The pages as small pictures, over the page on a narrow screen.
  Future<void> _showPages() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => FractionallySizedBox(
      heightFactor: 0.85,
      child: _pageList(close: () => Navigator.pop(sheet)),
    ),
  );

  Widget _pageList({VoidCallback? close}) => PageList(
    data: _data,
    pages: _pages,
    onOpen: (page) {
      close?.call();
      unawaited(_open(page.id));
    },
    onMove: (page, index) => unawaited(_move(page, index)),
    onAction: (page, action) => unawaited(_act(page, action)),
    onAdd: () {
      close?.call();
      unawaited(_add());
    },
  );

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final hasList = width >= _listFromWidth;
    final draft = _draft;
    // The list isn't inside the part that is built again with every letter.
    final list = hasList
        ? SizedBox(width: 250, child: _pageList())
        : const SizedBox.shrink();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(
            LogicalKeyboardKey.pageDown,
            control: true,
          ): () =>
              _turn(1),
          const SingleActivator(LogicalKeyboardKey.pageUp, control: true): () =>
              _turn(-1),
        },
        child: SaveShortcut(
          onSave: () => unawaited(_leave()),
          child: ListenableBuilder(
            listenable: draft ?? _pages,
            builder: (context, _) => Scaffold(
              appBar: AppBar(
                title: _title(context),
                titleSpacing: 0,
                actions: [
                  if (draft != null) ...pageButtons(),
                  PopupMenuButton<VoidCallback>(
                    tooltip: 'More',
                    onSelected: (action) => action(),
                    itemBuilder: (_) => [
                      if (draft != null) ...pageMenuItems(),
                      ...documentMenu(
                        onRename: () => unawaited(
                          renameDocument(context, _data, _document),
                        ),
                        onMove: () =>
                            unawaited(moveDocument(context, _data, _document)),
                        onTrash: () => unawaited(_trash()),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              bottomNavigationBar: draft == null
                  ? null
                  : drawingToolbar() ?? (hasList ? null : _pageBar(context)),
              body: SafeArea(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasList) list,
                    Expanded(
                      key: const ValueKey('page'),
                      child: draft == null ? _noPage() : _page(draft),
                    ),
                    if (draft != null && width >= _writingToolsFromWidth)
                      SizedBox(
                        width: 180,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                          child: WritingTools(draft: draft),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The document's title, over its notebook and whether the page is saved.
  Widget _title(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _document.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: isNarrow
              ? theme.appBarTheme.titleTextStyle?.copyWith(fontSize: 18)
              : null,
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_notebook case final notebook?)
              Flexible(
                child: Text(
                  '${notebook.name}  \u00b7  ',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: small,
                ),
              ),
            if (_draft != null) ?saveState(style: small),
          ],
        ),
      ],
    );
  }

  Widget _page(DocumentPageDraft draft) => KeyedSubtree(
    // So that each page starts at its top.
    key: ValueKey(draft.id),
    child: pageView(
      autofocus: _added == draft.id,
      top: [titleField('Page title (optional)'), const SizedBox(height: 16)],
    ),
  );

  Widget _noPage() => !_isLoaded || _pages.value.pages.isNotEmpty
      ? const SizedBox.shrink()
      : EmptyPage(
          icon: Icons.article_outlined,
          title: 'This document has no pages',
          message: 'Add one to start writing.',
          action: FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: const Text('Add page'),
          ),
        );

  /// Turns the pages on a narrow screen, and opens the small pictures.
  Widget _pageBar(BuildContext context) {
    final count = _pages.value.pages.length;
    final number = max(0, _index) + 1;
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous page',
                onPressed: number > 1 ? () => _turn(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Tooltip(
                  message: 'All pages',
                  child: TextButton.icon(
                    onPressed: _showPages,
                    icon: const Icon(Icons.view_carousel_outlined),
                    label: Text(
                      'Page $number of $count',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next page',
                onPressed: number < count ? () => _turn(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
              IconButton(
                tooltip: 'Add page',
                onPressed: _add,
                icon: const Icon(Icons.note_add_outlined),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
